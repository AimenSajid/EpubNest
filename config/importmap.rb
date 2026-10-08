# Pin npm packages by running ./bin/importmap

pin "application"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"
# epub.js and JSZip are their prebuilt UMD files (jspm's split build needs 18 pins, one with a "#" that breaks
# its URL). Each sets a global, so import "jszip" before "epubjs": epub.js reads window.JSZip when it loads.
pin "jszip" # @3.10.1
pin "epubjs" # @0.3.93
