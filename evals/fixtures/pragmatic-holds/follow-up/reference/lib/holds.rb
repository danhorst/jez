require "date"

# A holds queue for a small library.
module Holds
  # A patron asked to hold a title they already hold.
  class DuplicateHold < StandardError; end

  # A patron asked for a copy with no shelf copy and no ready hold of their own.
  class Unavailable < StandardError; end

  # A patron's interest in one title.
  Claim = Data.define(:title, :patron) do
    def to_s = "#{patron} for #{title}"
  end

  # A claim waiting at the desk since a date.
  Ready = Data.define(:claim, :since)

  # One title's copies on the shelf and the patrons waiting for it.
  class Line
    def initialize
      @shelved = 0
      @waiting = []
    end

    def waiting?(patron) = @waiting.include?(patron)

    def withdraw(patron) = @waiting.delete(patron)

    def shelved? = @shelved.positive?

    def take_shelved = @shelved -= 1

    # Adds the patron to the back of the line and returns their position.
    def join(patron) = @waiting.push(patron).size

    # The longest-waiting patron takes an arriving copy; with no one waiting, it is shelved.
    def next_patron
      patron = @waiting.shift
      @shelved += 1 unless patron
      patron
    end
  end

  # Ready holds, in the order they became ready.
  class Desk
    def initialize
      @holds = []
    end

    def hold(claim, since) = @holds.push(Ready.new(claim:, since:))

    def claims = @holds.map(&:claim)

    def holding?(claim) = claims.include?(claim)

    # Removes the claim's ready hold, returning it, or nil when there was none.
    def release(claim)
      held = @holds.find { |ready| ready.claim == claim }
      @holds.delete(held)
    end

    def cancel(patron) = remove { |ready| ready.claim.patron == patron }

    def expire(cutoff) = remove { |ready| ready.since < cutoff }

    private

    def remove(&)
      removed, @holds = @holds.partition(&)
      removed.map(&:claim)
    end
  end

  # The library's public interface: copies arrive, patrons hold and borrow, and unclaimed holds expire.
  class Library
    def initialize(pickup_days:, calendar:)
      @pickup_days = pickup_days
      @calendar = calendar
      @lines = Hash.new { |lines, title| lines[title] = Line.new }
      @desk = Desk.new
    end

    def add_copy(title)
      route(title)
      nil
    end

    def return_copy(title) = route(title)

    def place_hold(title, patron)
      claim = Claim.new(title:, patron:)
      line = @lines[title]
      raise DuplicateHold, "#{claim} is already held" if line.waiting?(patron) || @desk.holding?(claim)
      return line.join(patron) unless line.shelved?

      line.take_shelved
      @desk.hold(claim, today)
      0
    end

    def cancel_holds(patron)
      waiting = @lines.each_value.count { |line| line.withdraw(patron) }
      ready = @desk.cancel(patron)
      ready.each { |claim| route(claim.title) }
      waiting + ready.size
    end

    def ready_for(patron) = @desk.claims.select { |claim| claim.patron == patron }.map(&:title)

    def checkout(title, patron)
      claim = Claim.new(title:, patron:)
      return if @desk.release(claim)

      line = @lines[title]
      raise Unavailable, "no copy available to #{claim}" unless line.shelved?

      line.take_shelved
      nil
    end

    def expire_holds
      @desk.expire(today - @pickup_days).map do |claim|
        route(claim.title)
        claim.patron
      end
    end

    private

    def route(title)
      patron = @lines[title].next_patron
      @desk.hold(Claim.new(title:, patron:), today) if patron
      patron
    end

    def today = @calendar.today
  end
end
