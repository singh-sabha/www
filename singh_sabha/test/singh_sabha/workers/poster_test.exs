defmodule SinghSabha.Workers.PosterTest do
  use ExUnit.Case, async: true

  alias SinghSabha.Workers.Poster

  describe "normalize_times/1" do
    test "keeps a valid start and end" do
      event = %{"start" => "2027-01-03T10:00", "end" => "2027-01-03T13:00"}
      assert Poster.normalize_times(event) == event
    end

    test "gives an event with no end a one-hour duration" do
      assert %{"end" => "2027-01-01T11:00"} =
               Poster.normalize_times(%{"start" => "2027-01-01T10:00"})
    end

    test "fixes an end that repeats the start" do
      assert %{"end" => "2027-01-01T11:00"} =
               Poster.normalize_times(%{
                 "start" => "2027-01-01T10:00",
                 "end" => "2027-01-01T10:00"
               })
    end

    test "turns a date-only event into an all-day event" do
      assert %{"all_day" => true, "end" => "2027-01-01T00:00"} =
               Poster.normalize_times(%{
                 "start" => "2027-01-01T00:00",
                 "end" => "2027-01-01T00:00"
               })
    end

    test "keeps a multi-day date-only range" do
      assert %{"all_day" => true, "end" => "2027-01-03T00:00"} =
               Poster.normalize_times(%{
                 "start" => "2027-01-01T00:00",
                 "end" => "2027-01-03T00:00"
               })
    end
  end
end
