defmodule SinghSabhaWeb.Components.Modals.EditEvent do
  alias SinghSabhaWeb.Helpers.{Timezone, EventForm}
  use SinghSabhaWeb, :live_component

  alias SinghSabha.Events

  attr :origin_path, :string, required: true
  attr :id, :string, required: true
  attr :selected_event, :map, default: nil

  def render(assigns) do
    ~H"""
    <div class="contents">
      <.modal_frame
        title="Edit event"
        subtitle="Change the event's details, then save."
        on_close={JS.patch(@origin_path)}
      >
        <.form
          for={@form}
          phx-target={@myself}
          phx-change="validate_event"
          phx-submit="update_event"
        >
          <.modal_body>
            <div class="grid w-full grid-cols-1">
              <.input
                field={@form[:type]}
                type="select"
                label="Type"
                options={Enum.map(@event_types, &{&1.display_name, &1.id})}
                required
              />
              <.input
                field={@form[:occasion]}
                type="text"
                placeholder="Add the occasion"
                label="Occasion"
                required
              />
              <.event_time_fields form={@form} />
              <.input
                field={@form[:note]}
                type="textarea"
                label="Notes"
                placeholder="Add any notes or requests, for example, requesting an evening or afternoon Langar"
                rows="4"
              />
              <.input
                field={@form[:is_public]}
                type="checkbox"
                label="Show it on the public calendar"
              />
            </div>
          </.modal_body>

          <.modal_footer>
            <.button type="button" class="btn btn-ghost" phx-click={JS.patch(@origin_path)}>
              Cancel
            </.button>
            <.button type="submit" phx-disable-with="Saving..." class="btn btn-primary">
              Save changes
            </.button>
          </.modal_footer>
        </.form>
      </.modal_frame>
    </div>
    """
  end

  def update(assigns, socket) do
    event = assigns.selected_event
    form_event = Timezone.convert_event_to_local(event)

    {:ok,
     socket
     |> assign(assigns)
     |> assign(:event_types, Events.list_event_types(:all))
     |> assign(:form, to_form(Events.change_event(form_event), as: :edit_event))}
  end

  def handle_event("validate_event", %{"edit_event" => params}, socket) do
    form =
      socket.assigns.selected_event
      |> Events.change_event(EventForm.cast_params(params))
      |> to_form(action: :validate, as: :edit_event)

    {:noreply, assign(socket, form: form)}
  end

  def handle_event("update_event", %{"edit_event" => params}, socket) do
    updated_params = Timezone.convert_datetime_params(params)

    case Events.update_event(socket.assigns.selected_event, updated_params) do
      {:ok, event} ->
        Phoenix.PubSub.broadcast(SinghSabha.PubSub, "events", {:event_updated, event})
        send(self(), {:put_flash, :success, "Event updated!"})
        {:noreply, push_patch(socket, to: socket.assigns.origin_path)}

      {:error, %Ecto.Changeset{} = changeset} ->
        send(self(), {:put_flash, :error, "Error when updating event. Please try again."})
        {:noreply, assign(socket, form: to_form(changeset, as: :edit_event))}
    end
  end
end
