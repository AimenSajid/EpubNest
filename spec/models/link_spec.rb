require "rails_helper"

RSpec.describe Link, type: :model do
  it "is invalid without a title or url, and valid and unread without a note" do
    link = build_link(title: nil, url: nil)

    expect(link).not_to be_valid
    expect(link.errors.attribute_names).to include(:title, :url)
    expect(build_link(note: nil)).to have_attributes(valid?: true, read: false)
  end

  it "only takes http and https urls, with the spaces around them stripped" do
    expect(errors_on(build_link(url: "ftp://example.com/file"), :url)).to include("must start with http:// or https://")
    expect(build_link(url: "  https://example.com/article  ").url).to eq("https://example.com/article")
  end

  it "rejects a url already on the same user's list, but not someone else's" do
    user = create_user
    create_link(user: user, url: "https://example.com/article")

    expect(errors_on(build_link(user: user, url: "https://example.com/article"), :url)).to include("is already on your list")
    expect(build_link(url: "https://example.com/article")).to be_valid
  end

  it "allows a title, url and note up to their limits but not one over" do
    link = build_link(title: "a" * 256, url: "https://example.com/#{"a" * 2029}", note: "a" * 1001)

    expect(build_link(title: "a" * 255, url: "https://example.com/#{"a" * 2028}", note: "a" * 1000)).to be_valid
    expect(link).not_to be_valid
    expect(link.errors.attribute_names).to include(:title, :url, :note)
  end

  it "can't save what the validations reject, even when they're skipped" do
    link = create_link

    expect { build_link(user: create_user, title: nil).save!(validate: false) }.to raise_error(ActiveRecord::NotNullViolation)
    expect { build_link(user: link.user, url: link.url).save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    { title: "a" * 256, url: "a" * 2049, note: "a" * 1001 }.each do |column, value|
      expect { link.update_columns(column => value) }.to raise_error(ActiveRecord::CheckViolation)
    end
  end

  it "lists the newest links first with recent" do
    user = create_user
    older = create_link(user: user, created_at: 2.days.ago)
    newer = create_link(user: user, created_at: 1.day.ago)

    expect(Link.recent).to eq([ newer, older ])
  end

  it "turns into JSON with its fields and host, but not its user_id" do
    json = build_link(url: "https://example.com/article").as_json

    expect(json.keys).to contain_exactly("id", "title", "url", "note", "read", "created_at", "updated_at", "host")
    expect(json["host"]).to eq("example.com")
  end
end
