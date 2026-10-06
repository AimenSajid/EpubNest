require "rails_helper"

RSpec.describe Link, type: :model do
  describe "validations" do
    it "is invalid without a title" do
      link = build_link(title: nil)

      expect(link).not_to be_valid
      expect(link.errors[:title]).to include("can't be blank")
    end

    it "is invalid without a url" do
      link = build_link(url: nil)

      expect(link).not_to be_valid
      expect(link.errors[:url]).to include("can't be blank")
    end

    it "is valid without a note and starts out unread" do
      link = build_link(note: nil)

      expect(link).to be_valid
      expect(link.read).to be(false)
    end

    it "is invalid with a url that isn't http or https" do
      link = build_link(url: "ftp://example.com/file")

      expect(link).not_to be_valid
      expect(link.errors[:url]).to include("must start with http:// or https://")
    end

    it "strips spaces around the url" do
      link = build_link(url: "  https://example.com/article  ")

      expect(link.url).to eq("https://example.com/article")
    end

    it "can't be saved with nil columns, even when validations are skipped" do
      link = build_link(user: create_user, title: nil, url: nil)

      expect { link.save!(validate: false) }.to raise_error(ActiveRecord::NotNullViolation)
    end
  end

  describe "uniqueness" do
    let(:user) { create_user }

    before { create_link(user: user, url: "https://example.com/article") }

    it "is invalid when the same user saves the same url twice" do
      link = build_link(user: user, url: "https://example.com/article")

      expect(link).not_to be_valid
      expect(link.errors[:url]).to include("is already on your list")
    end

    it "lets a different user save the same url" do
      link = build_link(user: create_user, url: "https://example.com/article")

      expect(link).to be_valid
    end

    it "can't save a duplicate url for one user, even when validations are skipped" do
      link = build_link(user: user, url: "https://example.com/article")

      expect { link.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe "length limits" do
    it "is invalid with a title over 255 characters" do
      link = build_link(title: "a" * 256)

      expect(link).not_to be_valid
      expect(link.errors[:title]).to include("is too long (maximum is 255 characters)")
    end

    it "is invalid with a url over 2048 characters" do
      link = build_link(url: "https://example.com/#{"a" * 2029}")

      expect(link).not_to be_valid
      expect(link.errors[:url]).to include("is too long (maximum is 2048 characters)")
    end

    it "is invalid with a note over 1000 characters" do
      link = build_link(note: "a" * 1001)

      expect(link).not_to be_valid
      expect(link.errors[:note]).to include("is too long (maximum is 1000 characters)")
    end

    it "can't save a title over 255 characters, even when validations are skipped" do
      link = build_link(user: create_user, title: "a" * 256)

      expect { link.save!(validate: false) }.to raise_error(ActiveRecord::CheckViolation)
    end

    it "can't save a url over 2048 characters, even when validations are skipped" do
      link = build_link(user: create_user, url: "https://example.com/#{"a" * 2029}")

      expect { link.save!(validate: false) }.to raise_error(ActiveRecord::CheckViolation)
    end

    it "can't save a note over 1000 characters, even when validations are skipped" do
      link = build_link(user: create_user, note: "a" * 1001)

      expect { link.save!(validate: false) }.to raise_error(ActiveRecord::CheckViolation)
    end
  end

  describe "#as_json" do
    it "includes its fields and host but not its user_id" do
      link = build_link(url: "https://example.com/article")

      json = link.as_json

      expect(json.keys).to contain_exactly("id", "title", "url", "note", "read", "created_at", "updated_at", "host")
      expect(json["host"]).to eq("example.com")
    end
  end

  describe "scopes" do
    let(:user) { create_user }
    let!(:older) { create_link(user: user, read: true, created_at: 2.days.ago) }
    let!(:newer) { create_link(user: user, read: false, created_at: 1.day.ago) }

    it "lists the newest links first with recent" do
      expect(Link.recent).to eq([ newer, older ])
    end

    it "splits links into unread and already_read" do
      expect(Link.unread).to eq([ newer ])
      expect(Link.already_read).to eq([ older ])
    end
  end
end
