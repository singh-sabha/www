defmodule SinghSabha.UUIDv7Test do
  use SinghSabha.DataCase, async: true

  import SinghSabha.EventsFixtures

  alias SinghSabha.{Events, UUIDv7}

  test "generates version 7 UUIDs that sort by creation time" do
    a = UUIDv7.generate()
    Process.sleep(2)
    b = UUIDv7.generate()

    assert {:ok, ^a} = Ecto.UUID.cast(a)
    assert <<_::binary-size(14), "7", _::binary>> = a
    assert String.at(a, 19) in ~w(8 9 a b)
    assert a < b
  end

  test "new rows get UUIDv7 primary keys" do
    event = event_fixture()
    assert <<_::binary-size(14), "7", _::binary>> = event.id
  end

  test "get_event/1 finds events by UUID and ignores malformed ids" do
    event = event_fixture()

    assert Events.get_event(event.id).id == event.id
    assert Events.get_event("123") == nil
    assert Events.get_event(123) == nil
    assert Events.get_event("not-an-id") == nil
    assert Events.get_event(Ecto.UUID.generate()) == nil
  end
end
