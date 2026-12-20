defmodule SinghSabha.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    SinghSabha.Release.migrate()

    children = [
      SinghSabhaWeb.Telemetry,
      SinghSabha.Repo,
      {Oban, Application.fetch_env!(:singh_sabha, Oban)},
      {Cluster.Supervisor,
       [Application.get_env(:libcluster, :topologies), [name: Cluster.Supervisor]]},
      {Phoenix.PubSub, name: SinghSabha.PubSub},
      SinghSabhaWeb.Presence,
      SinghSabha.LiveStreamPoller,
      # One-off: moves the bundled construction photos into the gallery.
      SinghSabha.Gallery.Seed,
      # Start a worker by calling: SinghSabha.Worker.start_link(arg)
      # {SinghSabha.Worker, arg},
      # Start to serve requests, typically the last entry
      SinghSabhaWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: SinghSabha.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    SinghSabhaWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
