defmodule Levelup.Advisor.Schemas do
  @moduledoc """
  Embedded schemas for what the model must return. They are the contract
  between the prompts and the code: anything outside them is rejected.
  """

  defmodule StepNote do
    @moduledoc "Advisor text for one step."
    use Ecto.Schema
    import Ecto.Changeset

    @primary_key false
    embedded_schema do
      field :skill_id, :integer
      field :focus, :string
      field :exercise, :string
    end

    @doc false
    def changeset(note, attrs) do
      note
      |> cast(attrs, [:skill_id, :focus, :exercise])
      |> validate_required([:skill_id, :focus, :exercise])
      |> validate_length(:focus, max: 600)
      |> validate_length(:exercise, max: 600)
    end
  end

  defmodule SkipHint do
    @moduledoc "A suggestion to skip or shorten a step."
    use Ecto.Schema
    import Ecto.Changeset

    @primary_key false
    embedded_schema do
      field :skill_id, :integer
      field :reason, :string
    end

    @doc false
    def changeset(hint, attrs) do
      hint
      |> cast(attrs, [:skill_id, :reason])
      |> validate_required([:skill_id, :reason])
      |> validate_length(:reason, max: 300)
    end
  end

  defmodule Review do
    @moduledoc "The model's review of a whole path."
    use Ecto.Schema
    import Ecto.Changeset

    @primary_key false
    embedded_schema do
      field :summary, :string
      embeds_many :steps, StepNote
      embeds_many :skips, SkipHint
    end

    @doc false
    def changeset(review, attrs) do
      review
      |> cast(attrs, [:summary])
      |> validate_required([:summary])
      |> validate_length(:summary, max: 800)
      |> cast_embed(:steps)
      |> cast_embed(:skips)
    end
  end

  defmodule Challenge do
    @moduledoc "The model's answer to a question about the path order."
    use Ecto.Schema
    import Ecto.Changeset

    @primary_key false
    embedded_schema do
      field :answer, :string
      field :proposed_order, {:array, :integer}
    end

    @doc false
    def changeset(challenge, attrs) do
      challenge
      |> cast(attrs, [:answer, :proposed_order])
      |> validate_required([:answer])
      |> validate_length(:answer, max: 1_200)
    end
  end

  defmodule GoalTarget do
    @moduledoc "One skill a free-text goal maps to."
    use Ecto.Schema
    import Ecto.Changeset

    alias Levelup.Skills.Level

    @primary_key false
    embedded_schema do
      field :skill_id, :integer
      field :level, Ecto.Enum, values: Level.all()
    end

    @doc false
    def changeset(target, attrs) do
      target
      |> cast(attrs, [:skill_id, :level])
      |> validate_required([:skill_id, :level])
    end
  end

  defmodule GoalMapping do
    @moduledoc "The model's mapping of a free-text goal onto the graph."
    use Ecto.Schema
    import Ecto.Changeset

    @primary_key false
    embedded_schema do
      embeds_many :targets, GoalTarget
    end

    @doc false
    def changeset(mapping, attrs) do
      mapping
      |> cast(attrs, [])
      |> cast_embed(:targets, required: true)
    end
  end
end
