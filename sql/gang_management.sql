CREATE TABLE IF NOT EXISTS `dj_gang_stashes` (
    `id` INT NOT NULL AUTO_INCREMENT,
    `gang` VARCHAR(64) NOT NULL,
    `stash_type` VARCHAR(32) NOT NULL,
    `label` VARCHAR(100) DEFAULT NULL,
    `coords` LONGTEXT NOT NULL,
    `size` LONGTEXT DEFAULT NULL,
    `rotation` FLOAT NOT NULL DEFAULT 0,
    `slots` INT DEFAULT NULL,
    `weight` INT DEFAULT NULL,
    `created_by` VARCHAR(64) DEFAULT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `idx_gang` (`gang`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `dj_gang_money` (
    `gang` VARCHAR(64) NOT NULL,
    `balance` BIGINT NOT NULL DEFAULT 0,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`gang`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `dj_gang_money_logs` (
    `id` INT NOT NULL AUTO_INCREMENT,
    `gang` VARCHAR(64) NOT NULL,
    `citizenid` VARCHAR(64) NOT NULL,
    `action` VARCHAR(32) NOT NULL,
    `amount` BIGINT NOT NULL,
    `balance_after` BIGINT NOT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `idx_gang_logs` (`gang`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `dj_gang_ranks` (
    `gang` VARCHAR(64) NOT NULL,
    `grade` INT NOT NULL,
    `name` VARCHAR(64) NOT NULL,
    `isboss` TINYINT(1) NOT NULL DEFAULT 0,
    `bankAuth` TINYINT(1) NOT NULL DEFAULT 0,
    PRIMARY KEY (`gang`, `grade`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;