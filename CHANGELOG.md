Changelog for omniauth-ssoprovider
==================================

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

\[0.2.1\] - 2026-12-24
----------------------

The code is the same as in 0.2.0; only the gem's metadata changes.

### Fixed

*   The gem's page on rubygems.org links to its issues.

### Security

*   Publishing a version of the gem requires multi-factor authentication.

\[0.2.0\] - 2026-12-24
----------------------

`provider :ssoprovider` works, and the strategy does what an OAuth 2.1 / OpenID Connect client should do without extra options.

### Breaking

*   **PKCE is on by default** (`pkce: true`, S256).
*   **`scope` defaults to `openid profile email`.** Before, none was sent. A client that is not registered for these scopes gets `invalid_scope`; set `scope` to the ones it has.
*   **`resource` is sent by default** (`{site}/api`) when `user_info_url` is `/api/v1/userinfo`. `resource: false` turns it off.
*   **An id_token that cannot be verified ends the sign-in** with `invalid_id_token`. Before, id_tokens were ignored. Its `iss` must be the `site`; if it is not, set `issuer`.
*   **`uid` is the `sub`**, and only without one the `id`. For the hub they are the same.
*   A userinfo response without a `sub` and an `id`, or that is not a JSON object, ends the sign-in with `invalid_credentials`. Before, `uid` was an empty string.
*   Requires Ruby 3.1 or later; there is no upper bound anymore, so Ruby 4 works.
*   Requires `omniauth` 2.4.3, `omniauth-oauth2` 1.10.2 and `oauth2` 2.1.0 or later. See Security.
*   Removed `OmniAuth.ssoprovider_strategy`, which nothing used.

### Added

*   Verification of the id_token: signature (RS256, with the keys of `jwks_url`), `iss`, `aud`, `azp`, `nonce`, `exp` and `iat`. A `nonce` is sent with each sign-in. The userinfo document must be about the same user.
*   Options `resource`, `issuer`, `jwks_url`, and `userinfo`. With `userinfo: false` the user comes from the id_token, without a userinfo request.
*   `extra` also has `refresh_token`, `expires_at`, `scope` (the granted scopes), `id_token` (its claims), `roles` and `email_verified`. A key is missing if the server did not send its value; in particular, no `roles` means unknown, not none.
*   `jwt` is a runtime dependency.

### Fixed

*   `provider :ssoprovider` no longer raises `LoadError: Could not find matching strategy for :ssoprovider`.
*   `gem "omniauth-ssoprovider"` loads the strategy without a `require:` option.
*   A public client (no secret, or an empty one) sends its `client_id` in the body of the token request. Before, it sent an HTTP Basic header with an empty password, which the hub refuses.
*   The token request has the same `redirect_uri` as the authorization request, without the `code` and `state` of the callback (by `omniauth-oauth2` 1.10.2).
*   The gem no longer contains the packages of its earlier versions.

### Security

*   The raised versions keep out known vulnerabilities: OAuth logins leaking across redirects in `oauth2` before 2.1.0 (GHSA-h4fh-g8xf-8255, critical), and in `omniauth` host-header injection before 2.2.0 (CVE-2026-63183) and slow auth hashes before 2.4.3 (GHSA-hrv3-7rwv-g99h).
*   The README shows `OmniAuth.config.allowed_hosts`. Set it, or `full_host`: a forged `Host` header otherwise ends up in the callback URL.

### Upgrading from 0.1.2

Your application can delete:

*   `require: 'omniauth/strategies/ssoprovider'` in the Gemfile (it still works), and `gem 'omniauth-oauth2'` if only this strategy used it;
*   mounting by class: `provider OmniAuth::Strategies::SSOProvider, ...` becomes `provider :ssoprovider, ...`;
*   `strategy_class: OmniAuth::Strategies::SSOProvider` in a Devise configuration;
*   `pkce: true`;
*   `scope: 'openid profile email'`;
*   `authorize_params: { resource: "#{site}/api" }`.

Then check that:

*   the client is registered for `openid`, `profile` and `email`, or `scope` is set;
*   `OmniAuth.config.allowed_hosts` or `full_host` is set;
*   the failure page can handle `invalid_id_token`;
*   for another server than the hub: `issuer`, `jwks_url` and `resource` fit it, and `uid` does not change for your existing users because the server's `sub` differs from its `id`.

\[0.1.2\] - 2025-10-25
----------------------
### Changed

* fix(deps): Bump required Ruby version to support 3.x
  Updates `required_ruby_version` in the gemspec from `~> 2.6` to `">= 2.7.0", "< 4.0.0"`.
  This crucial maintenance fix resolves environment conflicts, enabling the gem to be installed and used in modern Ruby environments (like 3.1.4) and the Rails 7.1 SecureSSOHub application.

\[0.1.0\] - 2025-10-23
----------------------

### Added

*   **Initial proof-of-concept release** of the omniauth-ssoprovider gem.
    
*   Core implementation of the OmniAuth strategy for SSO Provider.
    
*   Support for the **OAuth 2.0 Authorization Code Flow** (handling the request and callback phases).
    
*   Basic configuration options for client\_id, client\_secret, and provider URLs.
    
*   Initial extraction of the **UID**, info hash (name, email), and credentials (access token).
    

### Changed

*   None (First release)
    

### Fixed

*   None (First release)