library_example("Cancel waiting and ready holds") do |library, clock|
  library.place_hold("A", "Kim")
  library.place_hold("B", "Kim")
  library.place_hold("C", "Kim")
  %w[B A].each do |title|
    library.add_copy(title)
    library.place_hold(title, "Max")
  end
  clock.today += 2
  raise "expected three cancellations" unless library.cancel_holds("Kim") == 3
  raise "expected zero on repeat" unless library.cancel_holds("Kim").zero?
  raise "release in readiness order" unless library.ready_for("Max") == %w[B A]
  raise "waiting cancellation creates no copy" unless library.place_hold("C", "Kim") == 1

  clock.today += 1
  raise "new pickup window for Max" unless library.expire_holds.empty?
end
