# Tags and custom fields

Tags are organization-scoped, normalized names. Companies and tags have a many-to-many relationship. Composite PostgreSQL foreign keys prevent a join record from referencing a company or tag in another tenant even if model validation is bypassed. Removing a tag from a company deletes only the join record.

Custom field definitions belong to an organization, with a stable key and one of text, integer or boolean. Values live in companies.custom_fields JSONB, with a GIN index and an object constraint. The application validates keys and types; the database does not enforce dynamic definitions. Field definitions are optional, cannot change key or type, and have no deletion UI. Editing values replaces the complete set submitted by the form. Blank values remove a key; false and zero are preserved.

The new UI supports tag creation/assignment/removal, tag filtering, definition creation and value editing. Owners and members can modify records; viewers can read but not mutate. PostgreSQL remains on the same default configuration.
