require "spec_helper"
require_relative "graphql_helper"

# "Today" must come from settings.time_zone, not from the server's time zone.
# One of the two zones (26 h apart) always has a different date than the
# server, so each pair below fails in one direction without the fix.
describe "today in the settings time zone" do
  let(:zone) do
    ["Pacific/Kiritimati", "Etc/GMT+12"]
      .find { |z| Time.now.in_time_zone(z).to_date != Date.today }
  end
  let(:zone_today) { Time.now.in_time_zone(zone).to_date }

  let(:user) { FactoryBot.create(:user) }

  before do
    database[:settings].update(time_zone: zone)
    FactoryBot.create(:requester_organization, user_id: user.id)
  end

  def create_request(inspection_start_date:, end_date:)
    bp = FactoryBot.create(:budget_period,
      inspection_start_date: inspection_start_date,
      end_date: end_date)
    FactoryBot.create(:request, user_id: user.id, budget_period_id: bp.id)
  end

  def movable_budget_period_ids(request)
    q = <<-GRAPHQL
      query($ids: [ID!]!) {
        budget_periods(whereRequestsCanBeMovedTo: $ids) { id }
      }
    GRAPHQL
    result = query(q, user.id, {ids: [request.id]})
    expect(result["errors"]).to be_nil
    result["data"]["budget_periods"].map { |bp| bp["id"] }
  end

  it "budget period ending today accepts no requests" do
    request = create_request(inspection_start_date: zone_today - 10.days,
      end_date: zone_today)
    expect(movable_budget_period_ids(request))
      .not_to include request.budget_period_id
  end

  it "budget period ending tomorrow accepts requests" do
    request = create_request(inspection_start_date: zone_today - 10.days,
      end_date: zone_today + 1.day)
    expect(movable_budget_period_ids(request))
      .to include request.budget_period_id
  end

  def request_state(request)
    q = <<-GRAPHQL
      query($ids: [ID!]!) {
        requests(id: $ids) { state }
      }
    GRAPHQL
    result = query(q, user.id, {ids: [request.id]})
    expect(result["errors"]).to be_nil
    result["data"]["requests"].first["state"]
  end

  it "inspection starting today is in approval" do
    request = create_request(inspection_start_date: zone_today,
      end_date: zone_today + 30.days)
    expect(request_state(request)).to eq "IN_APPROVAL"
  end

  it "inspection starting tomorrow is new" do
    request = create_request(inspection_start_date: zone_today + 1.day,
      end_date: zone_today + 30.days)
    expect(request_state(request)).to eq "NEW"
  end
end
