-- Rollback: 20261224_fee_audit_config_link
DROP INDEX IF EXISTS idx_fee_audit_log_fee_config;
ALTER TABLE fee_audit_log
  DROP COLUMN IF EXISTS fee_config_version,
  DROP COLUMN IF EXISTS fee_config_id;

-- Non-UUID ids cannot be stored in the old column type. Map them to a stable
-- md5-derived UUID so the entries are kept (strategy_name still identifies them).
ALTER TABLE fee_audit_log
  ALTER COLUMN strategy_id TYPE UUID USING (
    CASE
      WHEN strategy_id ~* '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$'
        THEN strategy_id::uuid
      ELSE md5(strategy_id)::uuid
    END
  );

DROP TRIGGER IF EXISTS fee_strategies_version ON fee_strategies;
DROP FUNCTION IF EXISTS bump_fee_strategies_version();
ALTER TABLE fee_strategies DROP COLUMN IF EXISTS version;
