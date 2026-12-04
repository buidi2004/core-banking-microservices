port Integer(ENV.fetch('HTTP_PORT', '8095'))
threads 1, 4
workers 0
environment ENV.fetch('RACK_ENV', 'production')
stdout_redirect nil, nil, true
