defmodule SinghSabhaWeb.Router do
  use SinghSabhaWeb, :router

  import SinghSabhaWeb.UserAuth

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {SinghSabhaWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug :fetch_current_scope_for_user
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  # Calendar files (.ics): no HTML negotiation or CSRF, but staff sessions count.
  pipeline :calendar_file do
    plug :fetch_session
    plug :fetch_current_scope_for_user
  end

  # Gallery photos, streamed from object storage. No session needed.
  scope "/media", SinghSabhaWeb do
    get "/*path", MediaController, :show
  end

  # Declared before the LiveView routes so "/calendar/feed.ics" isn't read as an event id.
  scope "/", SinghSabhaWeb do
    pipe_through :calendar_file

    get "/calendar/feed.ics", CalendarFeedController, :feed
    get "/calendar/:id/event.ics", CalendarFeedController, :event
    get "/bookings/:token/event.ics", CalendarFeedController, :booking
  end

  scope "/", SinghSabhaWeb do
    pipe_through :browser

    live_session :full_width,
      on_mount: [
        {SinghSabhaWeb.UserAuth, :mount_current_scope},
        {SinghSabhaWeb.Live.Layouts, :full_width}
      ] do
      live "/", HomeLive.Index, :index
    end

    live_session :default,
      on_mount: [
        {SinghSabhaWeb.UserAuth, :mount_current_scope},
        {SinghSabhaWeb.Hooks.PresenceHook, :default},
        {SinghSabhaWeb.Live.Layouts, :default}
      ] do
      live "/calendar", CalendarLive.Index, :index
      live "/calendar/new", CalendarLive.Index, :new
      live "/calendar/import", CalendarLive.Index, :import
      live "/calendar/import/:draft_id", CalendarLive.Index, :import_draft
      live "/calendar/import/:draft_id/:event_id", CalendarLive.Index, :import_edit
      live "/calendar/:id", CalendarLive.Index, :show
      live "/calendar/:id/edit", CalendarLive.Index, :edit

      live "/about", AboutLive.Index, :index
      live "/gallery", GalleryLive.Index, :index
      live "/gallery/:id", GalleryLive.Index, :show
      live "/bookings/:token", BookingLive.Show, :show
      live "/bookings/:token/anand-karaj", BookingLive.AnandKaraj, :new
    end

    # Stripe Checkout returns here; both redirect to the booking's status page.
    get "/payment/success", PaymentController, :success
    get "/payment/cancel", PaymentController, :cancel
  end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:singh_sabha, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: SinghSabhaWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end

  ## Authentication routes

  scope "/", SinghSabhaWeb do
    pipe_through [:browser, :require_authenticated_user]

    get "/staff/files/*path", StaffFileController, :show

    live_session :require_authenticated_user,
      on_mount: [
        {SinghSabhaWeb.UserAuth, :require_authenticated},
        {SinghSabhaWeb.Live.Layouts, :default}
      ] do
      live "/users/settings", UserLive.Settings, :edit
      live "/users/settings/confirm-email/:token", UserLive.Settings, :confirm_email

      live "/users/bookings", UserLive.Bookings, :index
      live "/users/anand-karaj/:id", UserLive.AnandKarajForm, :show
      live "/users/notifications", UserLive.Notifications, :index
      live "/users/notifications/:id", UserLive.Notifications, :review

      # Admins only: UserLive.Manage adds its own {UserAuth, :require_admin} on_mount.
      live "/users/manage", UserLive.Manage, :index
    end

    post "/users/update-password", UserSessionController, :update_password
  end

  scope "/", SinghSabhaWeb do
    pipe_through [:browser]

    live_session :current_user,
      on_mount: [
        {SinghSabhaWeb.UserAuth, :mount_current_scope},
        {SinghSabhaWeb.Live.Layouts, :empty}
      ] do
      live "/users/register", UserLive.Registration, :new
      live "/users/log-in", UserLive.Login, :new
      live "/users/log-in/:token", UserLive.Confirmation, :new
    end

    post "/users/log-in", UserSessionController, :create
    delete "/users/log-out", UserSessionController, :delete
  end

  scope "/", SinghSabhaWeb do
    pipe_through :browser

    # Anything no other route matched.
    get "/*path", PageController, :not_found
  end
end
