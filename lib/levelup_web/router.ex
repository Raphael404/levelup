defmodule LevelupWeb.Router do
  use LevelupWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {LevelupWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", LevelupWeb do
    pipe_through :browser

    live "/", HomeLive, :index
    live "/profiles/new", ProfileLive.Form, :new
    live "/profiles/:id", ProfileLive.Show, :show
    live "/profiles/:id/edit", ProfileLive.Form, :edit
    get "/profiles/:id/export", ExportController, :show
  end

  # Other scopes may use custom stacks.
  # scope "/api", LevelupWeb do
  #   pipe_through :api
  # end
end
