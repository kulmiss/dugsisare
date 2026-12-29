<?php

namespace App\Console\Commands;

use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use RuntimeException;

/**
 * Daily database backup in plain PHP (shared hosting often has no mysqldump).
 * Saved gzipped in storage/app/private/backups, last 7 days kept.
 */
class BackupDatabase extends Command
{
    protected $signature = 'dugsi:backup {--before-update : Save under its own name, so the daily backup is kept too}';

    protected $description = 'Back up the database to the server disk and keep 7 days.';

    public function handle(): int
    {
        $disk = Storage::disk('local');
        $name = $this->option('before-update')
            ? 'backups/before-update-'.now()->format('Y-m-d-His').'.sql.gz'
            : 'backups/db-'.now()->format('Y-m-d').'.sql.gz';
        // Written row by row to a gzip file, never held whole in memory: shared hosting
        // often allows only 128 MB per run, and the database grows past that.
        $tmp = tempnam(sys_get_temp_dir(), 'dugsi-backup-');
        try {
            $gz = gzopen($tmp, 'wb6');
            $this->dump(function (string $sql) use ($gz) {
                if (gzwrite($gz, $sql) !== strlen($sql)) {
                    throw new RuntimeException('Backup failed: could not write the temporary file. Is the disk full?');
                }
            });
            if (! gzclose($gz)) {
                throw new RuntimeException('Backup failed: could not finish the temporary file. Is the disk full?');
            }
            $in = fopen($tmp, 'rb');
            $saved = $disk->writeStream($name, $in);
            if (is_resource($in)) {
                fclose($in);
            }
            // Stop here on a full disk: going on would say "Saved" and delete an old, good backup.
            if (! $saved || $disk->size($name) !== filesize($tmp)) {
                $disk->delete($name);
                throw new RuntimeException("Backup failed: could not save $name. Is the disk full?");
            }
        } finally {
            @unlink($tmp);
        }

        $keep = (int) config('dugsi.backup_days', 7);
        foreach ($disk->files('backups') as $f) {
            if (preg_match('/db-(\d{4}-\d{2}-\d{2})\.sql\.gz$/', $f, $m) && $m[1] < now()->subDays($keep)->format('Y-m-d')) {
                $disk->delete($f);
            }
        }
        // One per update, however many there are in a day: keep the last five.
        $before = array_filter($disk->files('backups'), fn ($f) => str_starts_with(basename($f), 'before-update-'));
        rsort($before);
        $disk->delete(array_slice($before, 5));
        $this->info("Saved $name");

        return self::SUCCESS;
    }

    /** @param callable(string): mixed $out receives the SQL piece by piece */
    private function dump(callable $out): void
    {
        $db = DB::connection();
        $driver = $db->getDriverName();
        $out('-- Dugsi Sare backup '.now()->toIso8601String()."\n");
        $tables = $driver === 'sqlite'
            ? array_column($db->select("select name from sqlite_master where type='table' and name not like 'sqlite_%'"), 'name')
            : array_map(fn ($r) => array_values((array) $r)[0], $db->select('SHOW TABLES'));

        $mysql = $driver === 'mysql' || $driver === 'mariadb';
        if ($mysql) {
            // The restore must read the text as it was written, whatever the tool's default is.
            $out("SET NAMES utf8mb4;\nSET FOREIGN_KEY_CHECKS=0;\n");
            // MySQL sends every row of a table to PHP at once unless told otherwise.
            $db->getReadPdo()->setAttribute(\PDO::MYSQL_ATTR_USE_BUFFERED_QUERY, false);
        }
        try {
            foreach ($tables as $t) {
                if ($driver === 'sqlite') {
                    $create = $db->selectOne('select sql from sqlite_master where name = ?', [$t])->sql;
                } else {
                    $create = array_values((array) $db->selectOne("SHOW CREATE TABLE `$t`"))[1];
                }
                $out("\nDROP TABLE IF EXISTS `$t`;\n$create;\n");
                foreach ($db->table($t)->cursor() as $row) {
                    $vals = array_map(fn ($v) => $v === null ? 'NULL' : $db->getPdo()->quote((string) $v), (array) $row);
                    $out("INSERT INTO `$t` VALUES (".implode(',', $vals).");\n");
                }
            }
        } finally {
            if ($mysql) {
                $db->getReadPdo()->setAttribute(\PDO::MYSQL_ATTR_USE_BUFFERED_QUERY, true);
            }
        }
        if ($mysql) {
            $out("SET FOREIGN_KEY_CHECKS=1;\n");
        }
    }
}
