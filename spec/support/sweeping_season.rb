# Opt in only for examples whose relative dates must stay within one season.
# Area.sweeps filters by date_1's year, so offsets must not cross New Year.
# Do not freeze the whole suite: data-validation specs intentionally use the
# real current year to select the canonical datasets.
RSpec.shared_context "mid-season clock" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    travel_to Time.zone.local(2026, 6, 15, 12)
  end

  after do
    travel_back
  end
end
