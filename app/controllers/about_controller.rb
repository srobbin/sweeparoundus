class AboutController < ApplicationController
  content_security_policy only: :show do |policy|
    policy.frame_src(*policy.directives.fetch("frame-src"), "https://www.youtube-nocookie.com")
  end

  def show
  end
end
