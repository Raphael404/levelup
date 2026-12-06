defmodule LevelupWeb.ExportController do
  use LevelupWeb, :controller

  alias Levelup.{Export, Profiles}

  def show(conn, %{"id" => id}) do
    profile = Profiles.get_profile!(id)

    conn
    |> put_resp_content_type("text/markdown")
    |> put_resp_header(
      "content-disposition",
      ~s(attachment; filename="levelup-path-#{profile.id}.md")
    )
    |> send_resp(200, Export.markdown(profile))
  end
end
