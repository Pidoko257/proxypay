-- Migration: 20261224_fee_audit_config_link
-- Description: Link every fee_audit_log entry to the exact fee configuration
--              (id + version) that produced the fee.

-- Monotonic version per strategy. Maintained by a trigger so that no write path
-- can change a strategy without producing a new version. The matching contents
-- of each version are in fee_strategy_audit.new_values.
ALTER TABLE fee_strategies
  ADD COLUMN IF NOT EXISTS version INTEGER NOT NULL DEFAULT 1;

CREATE OR REPLACE FUNCTION bump_fee_strategies_version()
RETURNS TRIGGER AS $$
BEGIN
  NEW.version = OLD.version + 1;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS fee_strategies_version ON fee_strategies;
CREATE TRIGGER fee_strategies_version
  BEFORE UPDATE ON fee_strategies
  FOR EACH ROW EXECUTE FUNCTION bump_fee_strategies_version();

-- strategy_id was UUID, but SEP-6 logs ids such as 'sep6_XLM' and the engine
-- logs '' when no strategy matched. Those inserts were rejected (and the error
-- swallowed), so the entries were never stored.
ALTER TABLE fee_audit_log
  ALTER COLUMN strategy_id TYPE VARCHAR(255) USING strategy_id::text;

-- Deliberately no foreign key: audit entries must outlive the configuration.
-- NULL id = no configuration applied; NULL version = predates versioning.
ALTER TABLE fee_audit_log
  ADD COLUMN IF NOT EXISTS fee_config_id VARCHAR(255),
  ADD COLUMN IF NOT EXISTS fee_config_version VARCHAR(64);

UPDATE fee_audit_log
SET fee_config_id = strategy_id
WHERE fee_config_id IS NULL AND strategy_id <> '';

CREATE INDEX IF NOT EXISTS idx_fee_audit_log_fee_config
  ON fee_audit_log(fee_config_id, fee_config_version);
