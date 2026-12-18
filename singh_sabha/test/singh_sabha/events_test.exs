defmodule SinghSabha.EventsTest do
  use SinghSabha.DataCase

  alias SinghSabha.Events
  alias SinghSabha.Events.Event

  import SinghSabha.EventsFixtures

  describe "events" do
    @invalid_attrs %{}

    test "list_events/1 returns all scheduled events" do
      event = event_fixture()
      assert [%Event{id: id}] = Events.list_events(:all)
      assert id == event.id
    end

    test "list_events/1 :public only returns verified, paid, public events" do
      event_fixture()
      shown = event_fixture(%{is_verified: true, is_deposit_paid: true, is_public: true})

      assert [%Event{id: id}] = Events.list_events(:public)
      assert id == shown.id
    end

    test "get_event!/1 returns the event with given id" do
      event = event_fixture()
      assert Events.get_event!(event.id).id == event.id
    end

    test "create_event/1 with valid data creates a event" do
      type = event_type_fixture()

      attrs = %{
        type: type.id,
        occasion: "Vaisakhi",
        start: ~U[2027-04-14 16:00:00Z],
        end: ~U[2027-04-14 18:00:00Z]
      }

      assert {:ok, %Event{} = event} = Events.create_event(attrs)
      assert event.occasion == "Vaisakhi"
      refute event.all_day
    end

    test "create_event/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Events.create_event(@invalid_attrs)
    end

    test "create_event/1 rejects a timed event that ends when it starts" do
      type = event_type_fixture()

      assert {:error, changeset} =
               Events.create_event(%{
                 type: type.id,
                 occasion: "Zero minutes",
                 start: ~U[2027-03-01 17:00:00Z],
                 end: ~U[2027-03-01 17:00:00Z]
               })

      assert "must be after the start time" in errors_on(changeset).end
    end

    test "create_event/1 allows an all-day event that starts and ends on the same day" do
      type = event_type_fixture()

      assert {:ok, %Event{all_day: true}} =
               Events.create_event(%{
                 type: type.id,
                 occasion: "All day",
                 all_day: true,
                 start: ~U[2027-03-01 00:00:00Z],
                 end: ~U[2027-03-01 23:59:00Z]
               })
    end

    test "update_event/2 with valid data updates the event" do
      event = event_fixture()

      assert {:ok, %Event{occasion: "Renamed"}} =
               Events.update_event(event, %{occasion: "Renamed"})
    end

    test "update_event/2 with invalid data returns error changeset" do
      event = event_fixture()
      assert {:error, %Ecto.Changeset{}} = Events.update_event(event, %{occasion: ""})
      assert Events.get_event!(event.id).occasion == event.occasion
    end

    test "delete_event/1 deletes the event" do
      event = event_fixture()
      assert {:ok, %Event{}} = Events.delete_event(event)
      assert_raise Ecto.NoResultsError, fn -> Events.get_event!(event.id) end
    end

    test "change_event/1 returns a event changeset" do
      event = event_fixture()
      assert %Ecto.Changeset{} = Events.change_event(event)
    end
  end
end
