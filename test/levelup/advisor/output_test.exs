defmodule Levelup.Advisor.OutputTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias Levelup.Advisor.{Output, Schemas}

  test "takes the JSON object out of a fenced answer" do
    text = ~s(```json\n{"answer": "Python first.", "proposed_order": null}\n```)

    assert {:ok, %Schemas.Challenge{answer: "Python first."}} =
             Output.parse(text, Schemas.Challenge)
  end

  test "rejects a cut-off answer and logs why, without the text" do
    log =
      capture_log(fn ->
        assert {:error, :invalid_output} =
                 Output.parse(~s({"summary": "secret {"steps": [}), Schemas.Review)
      end)

    assert log =~ "the JSON doesn't parse"
    refute log =~ "secret"
  end

  test "names the fields that failed validation" do
    log =
      capture_log(fn ->
        assert {:error, :invalid_output} = Output.parse(~s({"steps": []}), Schemas.Review)
      end)

    assert log =~ "invalid fields [:summary]"
  end
end
