Rails.application.config.filter_parameters += [
  :passw, :secret, :token, :_key, :crypt, :salt, :certificate, :otp, :ssn, :email, :cvv, :cvc, /\Acode\z/, /\Astate\z/
]
