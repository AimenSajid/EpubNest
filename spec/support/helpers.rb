# All shared spec helpers live here. Included in every spec by spec/rails_helper.rb.
module SpecHelpers
  PASSWORD = "secret123"

  # An unsaved, valid user. Pass only the attributes a test cares about, e.g. build_user(email: nil).
  def build_user(**attributes)
    User.new({ name: "Aimen", email: "user-#{SecureRandom.hex(4)}@example.com", password: PASSWORD }.merge(attributes))
  end

  def create_user(**attributes)
    build_user(**attributes).tap(&:save!)
  end

  # An unsaved link with a unique URL, owned by an unsaved user unless one is given.
  def build_link(**attributes)
    Link.new({ user: build_user, title: "A good read", url: "https://example.com/#{SecureRandom.hex(4)}" }.merge(attributes))
  end

  def create_link(**attributes)
    build_link(**attributes).tap(&:save!)
  end

  # Signs in through the real sign-in form, so only works in request specs.
  def sign_in(user)
    post session_path, params: { email: user.email, password: PASSWORD }
  end
end
