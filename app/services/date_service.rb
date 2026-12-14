# frozen_string_literal: true
require "dry/monads"

module DateService
  extend Dry::Monads[:maybe]
  extend self

  def call(dates)
    Array(dates).compact_blank.map { |date| format_date(date).value_or(date) }
  rescue StandardError
    []
  end

  def to_proc
    method(:call).to_proc
  end

  private

    def format_date(date)
      case date
      when "XXXX"   then Some("unknown")
      when %r{/}    then handle_date_range(date)
      when /-/      then handle_hyphenated_date(date)
      when /X\z/    then Some(humanize_unspecified_digits(date))
      when /[?~]\z/ then Some(humanize_uncertain_year(date))
      else None()
      end
    end

    def handle_date_range(date)
      years = date.split("/")
      return None() if years.length != 2

      case date
      when /X\z/
        Some(years.map { |y| humanize_unspecified_digits(y) }.join(" to "))
      when /\?\z/
        clean_years = years.map { |y| y.delete("?") }
        Some("between #{clean_years[0]} and #{clean_years[1]}")
      else
        edtf_humanize(date)
      end
    end

    def handle_hyphenated_date(date)
      units = date.split("-")
      return handle_ym_format(date, units) if units.length == 2

      if date.start_with?("X")
        edtf_humanize("0000-#{units[1]}-#{units[2]}")
          .fmap { |text| "#{text[/[^,]+/]}, year unknown" }
      else
        edtf_humanize(date)
      end
    end

    def handle_ym_format(date, units)
      return edtf_humanize(date.delete("~")).fmap { |text| "#{text} approx." } if date.end_with?("~")

      if date.start_with?("X")
        edtf_humanize("0000-#{units[1]}")
          .fmap { |text| "#{text.split.first} (year unknown)" }
      else
        edtf_humanize(date)
      end
    end

    def edtf_humanize(edtf_string)
      Maybe(Date.edtf(edtf_string)).fmap(&:humanize)
    end

    def humanize_unspecified_digits(date)
      date.end_with?("XX") ? date.sub(/XX\z/, "00s") : date.sub(/X\z/, "0s")
    end

    def humanize_uncertain_year(date)
      date.gsub(/[?~]/, " approx.")
    end
end
