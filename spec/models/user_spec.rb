require "rails_helper"

RSpec.describe User, type: :model do
  it "is invalid without a name, email or password" do
    user = build_user(name: nil, email: nil, password: nil)

    expect(user).not_to be_valid
    expect(user.errors.attribute_names).to include(:name, :email, :password)
  end

  it "is invalid with an email someone already uses, whatever its case or spacing" do
    create_user(email: "reader@example.com")

    expect(errors_on(build_user(email: " Reader@Example.com "), :email)).to include("has already been taken")
  end

  it "allows a name of 50 characters but not 51" do
    expect(build_user(name: "a" * 50)).to be_valid
    expect(errors_on(build_user(name: "a" * 51), :name)).to include("is too long (maximum is 50 characters)")
  end

  it "starts its reader settings at serif, 100%, paged and following the system" do
    expect(build_user).to have_attributes(reader_font: "serif", reader_font_size: 100, reader_flow: "paged", reader_theme: "system")
  end

  it "is invalid with a font, layout or mode the reader doesn't offer" do
    user = build_user(reader_font: "comic", reader_flow: "spread", reader_theme: "sepia")

    expect(user).not_to be_valid
    expect(user.errors.attribute_names).to include(:reader_font, :reader_flow, :reader_theme)
  end

  it "allows only a whole font size from 80 to 200" do
    expect(build_user(reader_font_size: 80)).to be_valid
    expect(build_user(reader_font_size: 200)).to be_valid
    expect(errors_on(build_user(reader_font_size: 79), :reader_font_size)).to include("must be in 80..200")
    expect(errors_on(build_user(reader_font_size: 201), :reader_font_size)).to include("must be in 80..200")
    expect(errors_on(build_user(reader_font_size: 100.5), :reader_font_size)).to include("must be an integer")
  end

  it "requires a new password when changing it, since has_secure_password ignores a blank one" do
    user = User.find(create_user.id)

    user.password = ""

    expect(user.valid?(:password_change)).to be(false)
    expect(user.errors[:password]).to include("can't be blank")
  end

  it "can't save what the validations reject, even when they're skipped" do
    taken = create_user

    expect { build_user(name: nil).save!(validate: false) }.to raise_error(ActiveRecord::NotNullViolation)
    expect { build_user(email: taken.email).save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    [ { name: "a" * 51 }, { reader_font: "comic" }, { reader_flow: "spread" }, { reader_theme: "sepia" }, { reader_font_size: 201 } ].each do |bad|
      expect { build_user(**bad).save!(validate: false) }.to raise_error(ActiveRecord::CheckViolation)
    end
  end
end
