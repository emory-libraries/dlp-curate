# frozen_string_literal: true
require "rails_helper"

RSpec.describe DateService do
  describe ".call" do
    subject(:formatted_date) { described_class.call(date) }

    [
      ["unknown dates", "XXXX", "unknown"],
      ["known month with unknown year", "XXXX-10", "October (year unknown)"],
      ["single years", "1934", "1934"],
      ["years with a final unspecified digit", "193X", "1930s"],
      ["years with two final unspecified digits (2000s)", "20XX", "2000s"],
      ["years with two final unspecified digits (1900s)", "19XX", "1900s"],
      ["uncertain years", "1934?", "1934 approx."],
      ["approximate years", "1976~", "1976 approx."],
      ["known year ranges", "1981/1985", "1981 to 1985"],
      ["year ranges with unspecified digits", "194X/195X", "1940s to 1950s"],
      ["uncertain year ranges", "1942?/1944?", "between 1942 and 1944"],
      ["exact dates in YYYY-MM-DD format", "1934-09-07", "September 7, 1934"],
      ["known day and month with unknown year", "XXXX-09-07", "September 7, year unknown"],
      ["known month and year with unknown day", "1962-02", "February 1962"],
      ["uncertain month and year with unknown day", "1940-02~", "February 1940 approx."],
      ["unexpected formatting", "2019-XX-07", "2019-XX-07"],
      ["invalid multi-slash ranges", "1981/1985/1990", "1981/1985/1990"],
      ["nil input", nil, nil]
    ].each do |description, input, expected|
      context "with #{description}" do
        let(:date) { input }

        it { is_expected.to eq(Array(expected)) }
      end
    end

    it "can be passed as a proc to Enumerable methods" do
      expect(%w[XXXX 193X 1962-02].map(&described_class)).to eq([["unknown"], ["1930s"], ["February 1962"]])
    end
  end
end
