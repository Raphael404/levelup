defmodule Levelup.LLM.Gateway do
  @moduledoc """
  The only way the app calls an LLM.

  Each call:

    1. **checks out** with the gateway process, which owns the circuit
       breaker and the fault-injection switch;
    2. runs the provider in a `Task.Supervisor` child and waits with
       `Task.yield/2`, so a hung request is killed after the timeout and a
       crash can't take the caller down;
    3. **retries** transient errors (timeouts, 429, 5xx, network) with
       exponential backoff;
    4. **reports** the outcome, which updates the breaker, the recent-calls
       log shown in the UI, and emits `[:levelup, :llm, :call]` telemetry.

  The breaker opens after `:failure_threshold` failed calls in a row (3 by
  default) and lets one probe through after `:cooldown_ms` (30 s). While it's
  open, calls return `{:error, :circuit_open}` at once.

  Calls run in the caller's process; the GenServer only holds state, so a
  slow model never blocks other callers.

  ## Models

  The gateway also holds the selected model (`select_model/1`). Each call goes
  to that model's provider module with `model: id` in the options, so switching
  between Anthropic and OpenAI models needs no change anywhere else. See
  `Levelup.LLM.Models`.

  ## Fault injection

  `set_fault/1` makes every call fail in a chosen way, through the same code
  path as a real failure. It powers the "Simulate LLM outage" switch in the
  UI and the failure-mode tests:

    * `:timeout` - the provider hangs until the gateway gives up
    * `:server_error` - the provider answers HTTP 503
    * `:malformed_output` - the provider answers prose instead of JSON
  """

  use GenServer

  require Logger

  alias Levelup.LLM
  alias Levelup.LLM.{Models, Request}
  alias Levelup.LLM.Models.Model

  @faults [:timeout, :server_error, :malformed_output]
  @log_size 8
  @topic "llm:status"

  @type fault :: :timeout | :server_error | :malformed_output | nil
  @type breaker :: :closed | :open | :half_open
  @type status :: %{
          breaker: breaker(),
          failures: non_neg_integer(),
          fault: fault(),
          configured?: boolean(),
          recent: [map()],
          model: Model.t(),
          models: [%{model: Model.t(), available?: boolean()}]
        }

  ## Client

  @doc false
  def start_link(opts \\ []), do: GenServer.start_link(__MODULE__, opts, name: __MODULE__)

  @doc """
  Sends a request through the breaker, timeout and retry policy.

  Options: `:timeout` (ms per attempt), `:max_attempts`.
  """
  @spec complete(Request.t(), keyword()) :: {:ok, String.t()} | {:error, LLM.error()}
  def complete(%Request{} = request, opts \\ []) do
    started = System.monotonic_time()

    {result, attempts, model_id} =
      case GenServer.call(__MODULE__, :checkout) do
        {:ok, fault, model} ->
          {result, attempts} = attempt(request, fault, model, opts, 1)
          {result, attempts, model.id}

        {:error, :circuit_open} = error ->
          {error, 0, nil}
      end

    duration = System.monotonic_time() - started
    entry = entry(result, attempts, duration, model_id)
    GenServer.cast(__MODULE__, {:report, outcome(result), entry})
    emit_telemetry(result, attempts, duration)
    result
  end

  @doc """
  Breaker state, active fault, recent calls, the selected model and every
  model with whether its provider is configured, for the UI.
  """
  @spec status() :: status()
  def status do
    status = GenServer.call(__MODULE__, :status)

    Map.merge(status, %{
      configured?: Models.available?(status.model),
      models: Enum.map(Models.all(), &%{model: &1, available?: Models.available?(&1)})
    })
  end

  @doc """
  Selects the model for every following call. Only models whose provider is
  configured can be selected.
  """
  @spec select_model(String.t()) :: :ok | {:error, :unknown_model | :not_configured}
  def select_model(id) do
    with {:ok, model} <- Models.fetch(id) |> found(),
         true <- Models.available?(model) || {:error, :not_configured} do
      GenServer.call(__MODULE__, {:select_model, model})
    end
  end

  defp found({:ok, model}), do: {:ok, model}
  defp found(:error), do: {:error, :unknown_model}

  @doc "Turns fault injection on (one of #{inspect(@faults)}) or off (`nil`)."
  @spec set_fault(fault()) :: :ok
  def set_fault(fault) when fault in @faults or is_nil(fault),
    do: GenServer.call(__MODULE__, {:set_fault, fault})

  @doc "Closes the breaker and clears faults and history."
  @spec reset() :: :ok
  def reset, do: GenServer.call(__MODULE__, :reset)

  @doc "Fault kinds that `set_fault/1` accepts."
  @spec faults() :: [fault()]
  def faults, do: @faults

  @doc "Subscribes the caller to `{:llm_status, status}` messages."
  @spec subscribe() :: :ok | {:error, term()}
  def subscribe, do: Phoenix.PubSub.subscribe(Levelup.PubSub, @topic)

  defp attempt(request, fault, model, opts, attempt) do
    max_attempts = Keyword.get(opts, :max_attempts, LLM.config(:max_attempts, 2))

    case call_once(request, fault, model, opts) do
      {:error, reason} = error ->
        if LLM.transient?(reason) and attempt < max_attempts do
          Process.sleep(backoff(attempt))
          attempt(request, fault, model, opts, attempt + 1)
        else
          {error, attempt}
        end

      ok ->
        {ok, attempt}
    end
  end

  defp call_once(request, fault, model, opts) do
    timeout = timeout(fault, opts)
    opts = Keyword.merge(opts, timeout: timeout, model: model.id)

    task =
      Task.Supervisor.async_nolink(Levelup.LLM.TaskSupervisor, fn ->
        invoke(fault, model, request, opts)
      end)

    case Task.yield(task, timeout) || Task.shutdown(task, :brutal_kill) do
      {:ok, result} -> result
      {:exit, reason} -> {:error, {:crashed, reason}}
      nil -> {:error, :timeout}
    end
  end

  defp invoke(nil, %Model{module: module}, request, opts), do: module.complete(request, opts)
  defp invoke(:timeout, _model, _request, opts), do: Process.sleep(opts[:timeout] * 10)
  defp invoke(:server_error, _model, _request, _opts), do: {:error, {:http, 503}}

  defp invoke(:malformed_output, _model, _request, _opts),
    do: {:ok, "Great question! I would start with the basics and take it from there."}

  defp timeout(nil, opts), do: Keyword.get(opts, :timeout, LLM.config(:timeout, 20_000))
  defp timeout(_fault, _opts), do: LLM.config(:fault_timeout, 1_500)

  defp backoff(attempt), do: LLM.config(:backoff_ms, 250) * Integer.pow(2, attempt - 1)

  defp outcome({:ok, _text}), do: :success
  defp outcome({:error, reason}) when reason in [:no_api_key, :circuit_open], do: :ignored
  defp outcome({:error, _reason}), do: :failure

  defp entry(result, attempts, duration, model_id) do
    %{
      model: model_id,
      at: DateTime.utc_now(:second),
      result: if(match?({:ok, _}, result), do: :ok, else: elem(result, 1)),
      attempts: attempts,
      ms: System.convert_time_unit(duration, :native, :millisecond)
    }
  end

  defp emit_telemetry(result, attempts, duration) do
    :telemetry.execute(
      [:levelup, :llm, :call],
      %{duration: duration, attempts: attempts},
      %{outcome: outcome(result)}
    )

    case {outcome(result), result} do
      {:failure, {:error, reason}} ->
        Logger.warning("LLM call failed: #{inspect(reason)} after #{attempts} attempt(s)")

      _other ->
        :ok
    end
  end

  ## Server

  @impl GenServer
  def init(_opts), do: {:ok, initial_state(Models.default())}

  @impl GenServer
  def handle_call(:checkout, _from, %{breaker: :closed} = state),
    do: {:reply, {:ok, state.fault, state.model}, state}

  def handle_call(:checkout, _from, %{breaker: {:open, since}} = state) do
    if now_ms() - since >= LLM.config(:cooldown_ms, 30_000) do
      {:reply, {:ok, state.fault, state.model}, publish(%{state | breaker: :half_open})}
    else
      {:reply, {:error, :circuit_open}, state}
    end
  end

  # One probe is already out; everyone else waits for its result.
  def handle_call(:checkout, _from, %{breaker: :half_open} = state),
    do: {:reply, {:error, :circuit_open}, state}

  def handle_call(:status, _from, state), do: {:reply, public_status(state), state}

  def handle_call({:set_fault, fault}, _from, state),
    do: {:reply, :ok, publish(%{state | fault: fault})}

  # A new model gets a fresh breaker: the old model's failures say nothing
  # about the new one.
  def handle_call({:select_model, model}, _from, state),
    do: {:reply, :ok, publish(%{state | model: model, breaker: :closed, failures: 0})}

  def handle_call(:reset, _from, state), do: {:reply, :ok, publish(initial_state(state.model))}

  @impl GenServer
  def handle_cast({:report, outcome, entry}, state) do
    {:noreply, state |> record(entry) |> transition(outcome) |> publish()}
  end

  defp transition(state, :success), do: %{state | breaker: :closed, failures: 0}
  defp transition(%{breaker: :half_open} = state, :ignored), do: %{state | breaker: :closed}
  defp transition(state, :ignored), do: state

  defp transition(state, :failure) do
    failures = state.failures + 1

    if state.breaker == :half_open or failures >= LLM.config(:failure_threshold, 3),
      do: %{state | failures: failures, breaker: {:open, now_ms()}},
      else: %{state | failures: failures}
  end

  defp record(state, entry), do: %{state | recent: Enum.take([entry | state.recent], @log_size)}

  defp publish(state) do
    Phoenix.PubSub.broadcast(Levelup.PubSub, @topic, {:llm_status, public_status(state)})
    state
  end

  defp public_status(state) do
    %{
      breaker: breaker_name(state.breaker),
      failures: state.failures,
      fault: state.fault,
      recent: state.recent,
      model: state.model
    }
  end

  defp breaker_name({:open, _since}), do: :open
  defp breaker_name(name), do: name

  defp initial_state(model),
    do: %{breaker: :closed, failures: 0, fault: nil, recent: [], model: model}

  defp now_ms, do: System.monotonic_time(:millisecond)
end
