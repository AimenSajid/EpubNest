# Be sure to restart your server when you modify this file.

# A second line of defence: if anything ever slips past escaping (or out of an EPUB), the browser won't run it.
# See https://guides.rubyonrails.org/security.html#content-security-policy-header
Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self
    policy.script_src  :self
    # Styles stay inline-friendly: the progress bars set their width inline, and epub.js writes <style> and
    # the book's own CSS (as blob: URLs) into its iframe, which inherits this policy. Scripts, the risky part, stay strict.
    policy.style_src   :self, :unsafe_inline, :blob
    # epub.js serves a book's images and fonts from blob: URLs made from the downloaded file.
    policy.img_src     :self, :data, :blob
    policy.font_src    :self, :data, :blob
    policy.object_src  :none
    policy.base_uri    :self
    policy.form_action :self
    policy.frame_ancestors :none
  end

  # The importmap tags are inline scripts, so they carry this nonce. It's per session, not per request,
  # because Turbo keeps the first page's policy while it swaps in later pages. Not session.id: a first visit has none yet.
  config.content_security_policy_nonce_generator = ->(request) { request.session[:csp_nonce] ||= SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[ script-src ]
end
