# Two isolated Supabase projects

The test environment stays a long-lived Supabase project of its own, and the production environment is a second project in the same organization. Supabase's documented alternative, branching, needs the Pro plan and merges a branch into the base project. This organization is on the Free plan, and the test environment is the integration-test target, so it must not have a merge path into production. Schema changes travel as migrations in this repository and are applied to each project. The projects do not share data, accounts, or keys.
