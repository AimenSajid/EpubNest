require "rails_helper"

RSpec.describe User, type: :model do
  describe "validations" do
    it "is invalid without an email" do
      user = build_user(email: nil)

      expect(user).not_to be_valid
      expect(user.errors[:email]).to include("can't be blank")
    end

    it "is invalid without a name" do
      user = build_user(name: nil)

      expect(user).not_to be_valid
      expect(user.errors[:name]).to include("can't be blank")
    end

    it "is invalid without a password" do
      user = build_user(password: nil)

      expect(user).not_to be_valid
      expect(user.errors[:password]).to include("can't be blank")
    end

    it "is invalid with an email someone already uses, whatever its case or spacing" do
      create_user(email: "reader@example.com")
      user = build_user(email: " Reader@Example.com ")

      expect(user).not_to be_valid
      expect(user.errors[:email]).to include("has already been taken")
    end

    it "can't be saved with nil columns, even when validations are skipped" do
      user = build_user(name: nil, email: nil, password: nil)

      expect { user.save!(validate: false) }.to raise_error(ActiveRecord::NotNullViolation)
    end
  end

  describe "length limits" do
    it "is invalid with a name over 50 characters" do
      user = build_user(name: "a" * 51)

      expect(user).not_to be_valid
      expect(user.errors[:name]).to include("is too long (maximum is 50 characters)")
    end

    it "can't save a name over 50 characters, even when validations are skipped" do
      user = build_user(name: "a" * 51)

      expect { user.save!(validate: false) }.to raise_error(ActiveRecord::CheckViolation)
    end
  end
end
