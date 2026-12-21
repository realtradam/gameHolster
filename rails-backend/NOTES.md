# Backend notes

## Revisit Active Storage thumbnails for game cards

The Rails 8.1 upgrade explicitly disables image variants in `config/application.rb`. The `image_processing` gem is commented out in the `Gemfile`. Original uploads remain available.

If game lists load slowly, measure how much data the browser downloads for `card_img` images. Compare the originals with card-sized thumbnails generated using `image_processing` and libvips. Weigh bandwidth savings and image quality against processing time and storage costs before enabling variants.
