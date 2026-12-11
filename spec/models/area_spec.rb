require 'rails_helper'

RSpec.describe Area do
  describe '#sweeps' do
    include ActiveSupport::Testing::TimeHelpers

    after { travel_back }

    let(:area) { create(:area) }

    it 'includes only sweeps starting in the current year, even in December' do
      travel_to Time.zone.local(2026, 12, 31, 12)
      current = create(:sweep, area: area, date_1: Date.new(2026, 12, 31))
      create(:sweep, area: area, date_1: Date.new(2027, 1, 1))
      create(:sweep, area: area, date_1: Date.new(2025, 12, 31))

      expect(area.reload.sweeps).to contain_exactly(current)
    end

    it 'includes January sweeps and excludes sweeps starting in the previous year' do
      travel_to Time.zone.local(2027, 1, 1, 12)
      create(:sweep, area: area, date_1: Date.new(2026, 12, 31), date_2: Date.new(2027, 1, 1))
      current = create(:sweep, area: area, date_1: Date.new(2027, 1, 1))

      expect(area.reload.sweeps).to contain_exactly(current)
      expect(area.next_sweep).to eq(current)
    end
  end

  describe '.find_by_coordinates' do
    let!(:area) { create(:area) }

    it 'returns the area containing the given lat/lng' do
      result = Area.find_by_coordinates(41.885, -87.712)
      expect(result).to eq(area)
    end

    it 'returns nil when no area contains the given lat/lng' do
      result = Area.find_by_coordinates(42.0, -87.5)
      expect(result).to be_nil
    end

    it 'handles string coordinate values' do
      result = Area.find_by_coordinates("41.885", "-87.712")
      expect(result).to eq(area)
    end
  end

  describe '#next_sweep' do
    include_context "mid-season clock"

    let(:area) { create(:area) }
    let(:today) { Time.current.to_date }
    let(:future_sweep) { create(:sweep, area: area, date_1: today + 30, date_2: today + 31) }

    shared_examples 'returns the ongoing sweep' do
      it 'returns the ongoing sweep' do
        expect(area.next_sweep).to eq(ongoing_sweep)
      end
    end

    context 'with ongoing sweep' do
      context 'when today is the first day of sweep' do
        let!(:ongoing_sweep) { create(:sweep, area: area, date_1: today, date_2: today + 1, date_3: nil, date_4: nil) }

        include_examples 'returns the ongoing sweep'
      end

      context 'when today is the second day of four-day sweep' do
        let!(:ongoing_sweep) { create(:sweep, area: area, date_1: today - 1, date_2: today, date_3: today + 1, date_4: today + 2) }

        include_examples 'returns the ongoing sweep'
      end

      context 'when today is the second day of two-day sweep' do
        let!(:ongoing_sweep) { create(:sweep, area: area, date_1: today - 1, date_2: today, date_3: nil, date_4: nil) }

        include_examples 'returns the ongoing sweep'
      end

      context 'when today is the fourth day of four-day sweep' do
        let!(:ongoing_sweep) { create(:sweep, area: area, date_1: today - 3, date_2: today - 2, date_3: today - 1, date_4: today) }

        include_examples 'returns the ongoing sweep'
      end
    end

    context 'with no ongoing sweep but there are multiple future sweeps' do
      let!(:next_sweep) { create(:sweep, area: area, date_1: today + 1, date_2: today + 2, date_3: nil, date_4: nil) }

      it 'returns the next future sweep' do
        expect(area.next_sweep).to eq(next_sweep)
      end
    end

    context 'with no ongoing or future sweeps' do
      it 'returns nil' do
        expect(area.next_sweep).to be_nil
      end
    end

    context 'when the sweeps association is already loaded (eager-loaded)' do
      let!(:area) { create(:area) }
      let!(:upcoming) { create(:sweep, area: area, date_1: today + 7) }

      def sweeps_queries_during
        queries = []
        subscriber = lambda do |_name, _start, _finish, _id, payload|
          next if payload[:cached] || %w[SCHEMA TRANSACTION].include?(payload[:name])

          queries << payload[:sql] if payload[:sql]&.match?(/\bsweeps\b/)
        end

        ActiveSupport::Notifications.subscribed(subscriber, "sql.active_record") { yield }
        queries
      end

      it 'reads from the loaded association without issuing another sweeps query' do
        loaded_area = Area.includes(:sweeps).find(area.id)
        expect(loaded_area.sweeps).to be_loaded

        queries = sweeps_queries_during { loaded_area.next_sweep }

        expect(queries).to be_empty
      end

      it 'still returns the correct sweep when reading from the loaded association' do
        loaded_area = Area.includes(:sweeps).find(area.id)

        expect(loaded_area.next_sweep).to eq(upcoming)
      end
    end
  end
end
