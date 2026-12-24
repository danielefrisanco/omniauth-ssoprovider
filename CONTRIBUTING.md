Contributing to omniauth-ssoprovider
====================================

We welcome contributions to the omniauth-ssoprovider gem! Whether you're fixing bugs, adding new features, improving documentation, or just refining code quality, your help is appreciated.

Please follow these guidelines to make the contribution process smooth and effective for everyone.

🚀 How to Contribute
--------------------

The contribution flow generally follows the **Fork and Pull Request** model.

1.  **Fork** the repository on GitHub.
    
2.  `git clone` your fork and `cd omniauth-ssoprovider`
    
3.  `git checkout -b your-feature-branch`
    
4.  **Make your changes.** Be sure to follow the **Coding Standards** below.
    
5.  **Write Tests.** All new features or bug fixes must be accompanied by corresponding tests. The project uses **RSpec**.
    
6.  `bundle install`, then `bundle exec rake`, which runs the specs and RuboCop. CI does the same on every supported Ruby version.
    
7.  `git commit -m "feat: Add support for custom callback path"`
    
8.  `git push origin your-feature-branch`
    
9.  **Open a Pull Request (PR)** against the main branch of the original omniauth-ssoprovider repository. Provide a clear description of your changes and why they are needed.
    

🛠 Coding Standards
-------------------

To maintain consistency and readability across the project, please adhere to these standards:

### Ruby & Gem Specifics

*   **Ruby Style:** Follow standard Ruby conventions and use the [**RuboCop**](https://docs.rubocop.org/) configuration provided in the repository. `bundle exec rake` checks it.
    
*   **OmniAuth Conventions:** Ensure the strategy adheres to the established OmniAuth pattern, particularly how the uid, info hash, and credentials are formatted and returned.
    
*   **Dependencies:** Only introduce new dependencies if absolutely necessary. If you do, update the gemspec and ensure the dependencies are well-maintained.
    

### Documentation

*   **Inline Comments:** Use comments sparingly to explain non-obvious code.
    
*   **Documentation Updates:** If you change any public API or configuration options, please update the **README.md** and the **CHANGELOG.md** files in your pull request.
    

🚨 Reporting Bugs
-----------------

If you find a bug, please check the existing \[Issues\] section to see if it has already been reported. If not, open a new issue and include the following details:

1.  **Version of the gem** you are using (e.g., 0.1.0).
    
2.  **Steps to reproduce** the bug.
    
3.  **Expected behavior** vs. **actual behavior**.
    
4.  Any relevant **stack traces** or error messages.
    

✨ Suggesting Enhancements
-------------------------

We love new ideas! If you have a suggestion for a new feature or an improvement to existing functionality, please open an issue first to discuss the idea before starting work. This helps ensure that the feature aligns with the project's goals and avoids duplicate efforts.

Thank you for your interest in making omniauth-ssoprovider better!