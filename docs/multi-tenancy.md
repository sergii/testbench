# Organization isolation

Organizations own companies, and contacts, deals, activities and tasks inherit ownership through their company. Users have memberships with owner, member or viewer roles. Controllers explicitly scope records to the current authenticated membership. No global default_scope and no tenant ID accepted in company forms. Pipeline reporting receives an explicit scoped relation. Switching workspaces requires membership; membership deletion revokes access on the next request.

Development credentials are synthetic and seeded only in development. Passwords use Rails has_secure_password and bcrypt. Sessions are reset on login/logout. Test password hashing uses minimum cost, and authenticated test groups log in through the real request or browser. This is a benchmark fixture, not a complete production identity system (no registration, MFA, recovery or invitations). Viewers cannot mutate CRM records; owner and member currently share CRM write permissions.

Existing companies are backfilled to the demo organization on migration. No existing data is deleted. The schema and lockfile must be regenerated and verified through CI before merging. PostgreSQL settings remain unchanged.
