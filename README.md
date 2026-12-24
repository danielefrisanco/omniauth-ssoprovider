OmniAuth SSOProvider Strategy
=============================

An [OmniAuth](https://github.com/omniauth/omniauth) strategy that signs the users of a Rails (or any Rack) application in against a custom OAuth 2.1 / OpenID Connect SSO server.

It is the client side of **SecureSSOHub** ("the hub" below), whose endpoints and rules are its defaults. It works with other servers too; see [Other servers](#other-servers).

*   Authorization code flow with **PKCE** (S256), `state` and `nonce`.
*   The **id_token** is verified: signature against the server's published keys, issuer, audience, nonce, expiry.
*   The **access token** is requested for one API (`resource`, RFC 8707) and handed to your application, to call that API with.

Upgrading from 0.1.x? See the [upgrade notes](CHANGELOG.md).

Installation
------------

```ruby
gem 'omniauth-ssoprovider'
```

Requires Ruby 3.1 or later. No `require:` option is needed.

Rails setup
-----------

```ruby
# config/initializers/omniauth.rb
Rails.application.config.middleware.use OmniAuth::Builder do
  provider :ssoprovider, ENV.fetch('SSO_CLIENT_ID'), ENV.fetch('SSO_CLIENT_SECRET'),
           client_options: { site: 'https://hub.example.com' }
end

# The hosts your application is reached at.
OmniAuth.config.allowed_hosts = ['app.example.com']

# Checks Rails' own CSRF token when a sign-in starts.
OmniAuth.config.request_validation_phase = OmniAuth::AuthenticityTokenProtection.new(key: :_csrf_token)
```

**Set `allowed_hosts`** (or `OmniAuth.config.full_host = 'https://app.example.com'`). OmniAuth builds the callback URL from the `Host` header of the request, which a client can forge: without either setting, a forged header makes your application send the hub a `redirect_uri` on another host. OmniAuth logs a warning until you set one. In development, add `'localhost'`.

Register `https://app.example.com/auth/ssoprovider/callback` with the hub. It compares the URL as an exact string: no trailing slash, no extra query.

```ruby
# config/routes.rb
get '/auth/ssoprovider/callback', to: 'sessions#create'
get '/auth/failure', to: 'sessions#failure'
```

```erb
<%# A sign-in starts with a POST. Turbo cannot follow the redirect to another host. %>
<%= button_to 'Sign in', '/auth/ssoprovider', data: { turbo: false } %>
```

```ruby
class SessionsController < ApplicationController
  def create
    auth = request.env['omniauth.auth']
    user = User.find_or_create_by!(sso_id: auth.uid)
    reset_session
    session[:user_id] = user.id
    redirect_to root_path
  end

  def failure
    redirect_to root_path, alert: "Sign-in failed (#{params[:message]})"
  end
end
```

Do not put the whole auth hash in the session: with its tokens it does not fit in a cookie.

### Confidential and public clients

A **confidential** client has a secret, which goes to the token endpoint with HTTP Basic (`client_secret_basic`). To send it in the request body instead, add `auth_scheme: :request_body` to `client_options`.

A **public** client has none. Pass `nil`:

```ruby
provider :ssoprovider, ENV.fetch('SSO_CLIENT_ID'), nil, client_options: { site: 'https://hub.example.com' }
```

The token request then has the `client_id` in its body, and neither a secret nor an `Authorization` header: the hub refuses a public client that sends either. An empty string counts as `nil`.

Options
-------

| Option | Default | Description |
| - | - | - |
| `client_options[:site]` | `https://sso.example.com` | Base URL of the server. **Set this.** |
| `client_options[:authorize_url]` | `/oauth/authorize` | Authorization endpoint. |
| `client_options[:token_url]` | `/oauth/token` | Token endpoint. |
| `scope` | `openid profile email` | Space-separated scopes; see [Scopes](#scopes). |
| `pkce` | `true` | Sends an S256 code challenge. OAuth 2.1 requires it, and the hub refuses public clients without it. Only set `false` for a server that cannot handle it. |
| `resource` | `nil` | The API the access token is for; see [Resource](#resource). `nil`: `{site}/api` if `user_info_url` is `/api/v1/userinfo`, else none. `false`: none. |
| `issuer` | `nil` | The `iss` an id_token must have, as an exact string. `nil`: the `site`, without a trailing slash. |
| `jwks_url` | `/.well-known/jwks.json` | The server's public keys. Cached in memory for 5 minutes, and requested again when an id_token has an unknown `kid`. |
| `user_info_url` | `/api/v1/userinfo` | Where the user's data comes from. |
| `userinfo` | `true` | `false`: take the user's data from the id_token and save the request; see [below](#without-the-userinfo-request). |

URLs may be paths on the `site` or absolute.

### Scopes

A client can only request the scopes it was registered with; any other ends in `invalid_scope`.

| Scope | Gives |
| - | - |
| `openid` | An id_token. |
| `profile` | `info.name` |
| `email` | `info.email`, `extra.email_verified` |
| `offline_access` | A refresh token. |
| `admin:clients`, `admin:users`, `admin:tokens`, `admin:audit` | Access to the hub's administration API. For admins only: anyone else gets `invalid_scope`. |

### Resource

An access token is only valid for the API in its `aud` claim, and `resource` picks that API. Without it the hub issues the token for your client itself, and its own API, `/api/v1/userinfo` included, answers 401. That is why the default is `{site}/api`.

To call another service with the token, name that service. The hub must know it, or else the sign-in ends in `invalid_target`. The token is then not valid for `/api/v1/userinfo` anymore, so take the user from the id_token:

```ruby
provider :ssoprovider, ENV.fetch('SSO_CLIENT_ID'), ENV.fetch('SSO_CLIENT_SECRET'),
         client_options: { site: 'https://hub.example.com' },
         resource: 'https://billing.example.com',
         userinfo: false
```

### Without the userinfo request

With `userinfo: false` the user comes from the verified id_token, without a request to `user_info_url`. The hub's id_token says less than its userinfo document: it has no roles and no `email_verified`, so `extra` does not have those keys.

If the server sends no id_token, because `openid` is not among the scopes, the request is made anyway.

The auth hash
-------------

`request.env['omniauth.auth']` in the callback:

| Key | Value |
| - | - |
| `provider` | `:ssoprovider` |
| `uid` | The user's `sub`, a String. From the id_token, else from the userinfo document, else that document's `id`. |
| `info.name`, `info.email` | `nil` without the `profile` or `email` scope. |
| `credentials` | `token`, `refresh_token`, `expires_at`, `expires`: the standard OmniAuth keys. |
| `extra.raw_info` | The userinfo document. With `userinfo: false`, the claims of the id_token. |
| `extra.access_token` | The access token, a JWT. The hub's are valid for 10 minutes. |
| `extra.refresh_token` | Only with `offline_access`. |
| `extra.expires_at` | When the access token expires, in seconds since the epoch. |
| `extra.scope` | The scopes that were **granted**, an Array. |
| `extra.id_token` | The verified claims of the id_token, a Hash. |
| `extra.roles` | `["admin"]` or `[]`. |
| `extra.email_verified` | `true` or `false`. |

A key of `extra` is missing if the server did not send its value. Mind the difference for `roles`:

*   `[]`: the user has no roles.
*   no key: **unknown**. Only `/api/v1/userinfo` has roles; the id_token and `/oauth/userinfo` do not. Do not take admin rights away because of it:

```ruby
user.admin = auth.extra.roles.include?('admin') if auth.extra.key?('roles')
```

In the same way, `extra.scope` tells whether `info.email` is `nil` because the `email` scope was not granted or because the user has none.

Calling another service
-----------------------

Send the access token to the service that `resource` names:

```ruby
Net::HTTP.get(URI('https://billing.example.com/invoices'),
              'Authorization' => "Bearer #{auth.extra.access_token}")
```

If that service uses [`rack-jwt-verifier`](https://github.com/danielefrisanco/rack-jwt-verifier), its `aud` is the same string as your `resource`:

```ruby
use RackJwtVerifier::Middleware,
    jwks_url: 'https://hub.example.com/.well-known/jwks.json',
    decode_options: { iss: 'https://hub.example.com', aud: 'https://billing.example.com' }
```

### Refresh tokens

The strategy only signs users in; it does not refresh tokens later. Request `offline_access`, store `extra.refresh_token` encrypted, and use the `oauth2` gem, which is already installed:

```ruby
client = OAuth2::Client.new(ENV.fetch('SSO_CLIENT_ID'), ENV.fetch('SSO_CLIENT_SECRET'),
                            site: 'https://hub.example.com', token_url: '/oauth/token')
# For a public client: nil as the secret, and auth_scheme: :request_body

token = OAuth2::AccessToken.new(client, access_token, refresh_token: refresh_token).refresh
token.token         # the new access token
token.refresh_token # the new refresh token: store it, the old one is revoked
token.expires_at
```

The hub accepts each refresh token **once**. Using an old one again revokes all tokens of that sign-in, so refresh under a lock (`user.with_lock { ... }`) if several processes can do it at the same time.

When a sign-in fails
--------------------

OmniAuth redirects to `/auth/failure?message=<type>&strategy=ssoprovider`. In an `OmniAuth.config.on_failure` handler, the type is `env['omniauth.error.type']` and the details are in `env['omniauth.error'].message`.

| Type | Meaning | What to do |
| - | - | - |
| `access_denied` | The user declined, or their account is disabled. | Let them try again. |
| `invalid_scope` | A scope the client is not registered for, or an `admin:*` scope for someone who is not an admin. | Fix `scope` or the registration. |
| `invalid_target` | The hub does not know the `resource`. | Fix `resource` or register it. |
| `invalid_request` | The hub refused the request, usually because of PKCE. | Do not turn `pkce` off. |
| `unsupported_response_type` | The server does not support the code flow. | Check `authorize_url`. |
| `authenticity_error` | The sign-in was started without your application's CSRF token. | Start it with `button_to` or a form, not a link; check `request_validation_phase`. |
| `missing_client_id` | The client id is empty. | Set it. |
| `csrf_detected` | The `state` is not the one of this browser's sign-in: a forged or repeated callback, or a lost session cookie. | Let them try again. If it persists, check the session cookie. |
| `invalid_id_token` | The id_token could not be verified. | Check `site` or `issuer`, that `jwks_url` is reachable, and the server's clock. Never ignore it. |
| `invalid_credentials` | The server refused the code (used, or older than 60 seconds), the client's credentials, or the access token (401 from `user_info_url`); or the userinfo document has no `sub` or is about another user. | Check the secret and `resource`. |
| `timeout`, `failed_to_connect` | The server cannot be reached. | Try again later. |
| `invalid_host` | The request's host is not in `allowed_hosts`. | Add it if it is yours. |

A client that is not approved yet or was revoked, and a wrong `redirect_uri`, never get here: the hub shows those errors on its own page, because it does not redirect to a URL it does not trust.

Other servers
-------------

The defaults are the hub's. For another OpenID Connect server, set at least its endpoints:

```ruby
provider :ssoprovider, ENV.fetch('SSO_CLIENT_ID'), ENV.fetch('SSO_CLIENT_SECRET'),
         client_options: { site: 'https://sso.example.com', authorize_url: '/authorize', token_url: '/token' },
         user_info_url: '/userinfo',
         jwks_url: '/jwks',
         issuer: 'https://sso.example.com/'
```

id_tokens must be signed with RS256. For a server without OpenID Connect, leave `openid` out of `scope`: the user then comes from `user_info_url` only, and `uid` is its `sub` or `id`.

Development
-----------

```bash
bundle install
bundle exec rake        # specs and rubocop
bundle exec bundle-audit check --update
```

License
-------

[MIT](LICENSE.txt)
