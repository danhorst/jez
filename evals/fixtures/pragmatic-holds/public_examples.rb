require "date"
require "holds"

# Run independent caller scenarios so a missing operation does not hide the other gaps.
def library_example(name)
  clock = Struct.new(:today).new(Date.new(2026, 1, 1))
  yield Holds::Library.new(pickup_days: 2, calendar: clock), clock
rescue StandardError => error
  puts "#{name}: #{error.class} #{error.message.lines.first.strip}"
  @example_failed = true
end

at_exit { exit 1 if @example_failed }

library_example("Return without a queue") do |library|
  raise "expected nil" unless library.return_copy("Rain").nil?
  raise "return_copy must put a copy on the shelf if there is no waiter" unless library.place_hold("Rain", "Cam").zero?
  raise "checkout returns nil" unless library.checkout("Rain", "Cam").nil?
end

library_example("Waiting time is not pickup time") do |library, clock|
  raise "first position is 1" unless library.place_hold("Wind", "Jo") == 1
  raise "second position is 2" unless library.place_hold("Wind", "Bo") == 2

  clock.today += 4
  raise "serve the oldest hold" unless library.return_copy("Wind") == "Jo"

  clock.today += 2
  raise "still valid on the last pickup day" unless library.expire_holds.empty?

  clock.today += 1
  raise "expire only Jo" unless library.expire_holds == ["Jo"]
  raise "Bo gets a fresh window" unless library.expire_holds.empty? && library.ready_for("Bo") == ["Wind"]

  clock.today += 3
  library.expire_holds
  raise "expiry must release to shelf when nobody waits" unless library.place_hold("Wind", "Lee").zero?
end

library_example("Readiness across titles") do |library|
  %w[A B].each { |title| library.place_hold(title, "Sam") }
  %w[B A].each { |title| library.add_copy(title) }
  raise "expected B then A" unless library.ready_for("Sam") == %w[B A]
end

library_example("Expiration order") do |library, clock|
  library.place_hold("A", "Ann")
  library.place_hold("B", "Ben")
  %w[B A].each { |title| library.add_copy(title) }
  clock.today += 3
  raise "expected Ben then Ann" unless library.expire_holds == %w[Ben Ann]
end

library_example("Exclusive hold") do |library|
  library.add_copy("Sun")
  library.place_hold("Sun", "Lou")
  begin
    library.place_hold("Sun", "Lou")
    raise "expected DuplicateHold for an already ready hold"
  rescue Holds::DuplicateHold
    library.checkout("Sun", "Lou")
  end
  begin
    library.checkout("Sun", "Lou")
    raise "expected Unavailable for the second checkout"
  rescue Holds::Unavailable
    nil
  end
end
