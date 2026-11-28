# Notes, comments and attachments

Notes belong to a company and may refer to either that company or one of its deals (polymorphic association). The database enforces organization/company ownership; Rails validates the polymorphic target. Comments belong to a note. Notes and comments keep their content if an author is removed. Company and deal deletion cleans up dependent notes, comments and attachments.

A note may have one file (text, PDF, JPEG or PNG, up to 2 MB). ActiveStorage uses local Disk services. Default signed-URL routes are disabled. Download uses a CRM route that authenticates the current membership and scopes both company and note, sends an attachment rather than inline rendering, and disables caching. Viewers can read and download but cannot mutate. Upload is multipart, not direct-to-cloud. No preview generation, antivirus, or external storage provider is configured; this is a synthetic benchmark fixture, not a production document management system.

Tests use synthetic files only. ActiveStorage deletion is asynchronous by default and the test adapter does not process jobs automatically. Test storage uses tmp/storage; file cleanup should run outside timed benchmark workloads.
