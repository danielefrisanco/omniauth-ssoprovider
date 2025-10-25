Changelog for omniauth-ssoprovider
==================================

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

\[Unreleased\]
--------------

### Added

*   Placeholder for new features currently under development.
    

### Changed

*   Placeholder for modifications to existing functionality.
    

### Fixed

*   Placeholder for resolved bugs or issues.
    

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