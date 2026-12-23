require "spec_helper"
require "nokogiri"
require_relative "graphql/graphql_helper"

describe "instance banner" do
  let(:user) { User.find(id: FactoryBot.create(:admin).user_id) }

  def get_html(path)
    session = GraphqlQuery.new("", user.id)
      .instance_variable_get(:@cookies)["leihs-user-session"]
    Faraday.get("#{http_base_url}#{path}") do |req|
      req.headers["Accept"] = "text/html"
      req.headers["Cookie"] = "leihs-user-session=#{session}"
    end
  end

  def set_banner(text)
    database[:system_and_security_settings].update(instance_banner_text: text)
  end

  it "is absent when the text is not set" do
    resp = get_html("/procure/")
    expect(resp.headers["x-robots-tag"]).to be_nil
    doc = Nokogiri::HTML(resp.body)
    expect(doc.at_css("#app, #root, body")).to be
    expect(doc.at_css("#leihs-instance-banner")).to be_nil
  end

  it "is on procure pages when set" do
    set_banner "STAGING"
    ["/procure/", "/procure/requests"].each do |path|
      resp = get_html(path)
      expect(resp.headers["x-robots-tag"]).to eq "noindex, nofollow"
      doc = Nokogiri::HTML(resp.body)
      expect(doc.at_css("body > #leihs-instance-banner").text).to eq "STAGING"
      expect(doc.at_css("head > meta[name='robots']")["content"])
        .to eq "noindex,nofollow"
    end
  end
end
