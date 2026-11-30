ALTER TABLE invitations
    ALTER COLUMN email TYPE VARCHAR(320),
    ALTER COLUMN token_hash TYPE VARCHAR(64),
    ALTER COLUMN status TYPE VARCHAR(30);

ALTER TABLE invitations
    RENAME CONSTRAINT invitations_token_hash_key TO uk_invitations_token_hash;

CREATE INDEX idx_invitations_email
    ON invitations(email);

CREATE INDEX idx_invitations_status
    ON invitations(status);
