defmodule SinghSabha.Workers.FormReminders do
  @moduledoc "Daily: chases Anand Karaj booking forms that haven't been uploaded."
  use Oban.Worker, queue: :default, max_attempts: 3

  @impl true
  def perform(_job) do
    SinghSabha.AnandKaraj.send_form_reminders()
    :ok
  end
end
