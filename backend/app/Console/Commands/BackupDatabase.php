<?php

namespace App\Console\Commands;

use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

/**
 * Daily database backup in plain PHP (shared hosting often has no mysqldump).
 * Saved gzipped in storage/app/private/backups, last 7 days kept.
 */
class BackupDatabase extends Command
{
    protected $signature = 'dugsi:backup';

    protected $description = 'Back up the database to the server disk and keep 7 days.';

    public function handle(): int
    {
        $disk = Storage::disk('local');
        $name = 'backups/db-'.now()->format('Y-m-d').'.sql.gz';
        $sql = $this->dump();
        $disk->put($name, gzencode($sql, 6));

        $keep = (int) config('dugsi.backup_days', 7);
        foreach ($disk->files('backups') as $f) {
            if (preg_match('/db-(\d{4}-\d{2}-\d{2})\.sql\.gz$/', $f, $m) && $m[1] < now()->subDays($keep)->format('Y-m-d')) {
                $disk->delete($f);
            }
        }
        $this->info("Saved $name");

        return self::SUCCESS;
    }

    private function dump(): string
    {
        $db = DB::connection();
        $driver = $db->getDriverName();
        $out = '-- Dugsi Sare backup '.now()->toIso8601String()."\n";
        $tables = $driver === 'sqlite'
            ? array_column($db->select("select name from sqlite_master where type='table' and name not like 'sqlite_%'"), 'name')
            : array_map(fn ($r) => array_values((array) $r)[0], $db->select('SHOW TABLES'));

        if ($driver === 'mysql' || $driver === 'mariadb') {
            $out .= "SET FOREIGN_KEY_CHECKS=0;\n";
        }
        foreach ($tables as $t) {
            if ($driver === 'sqlite') {
                $create = $db->selectOne('select sql from sqlite_master where name = ?', [$t])->sql;
            } else {
                $create = array_values((array) $db->selectOne("SHOW CREATE TABLE `$t`"))[1];
            }
            $out .= "\nDROP TABLE IF EXISTS `$t`;\n$create;\n";
            foreach ($db->table($t)->cursor() as $row) {
                $vals = array_map(fn ($v) => $v === null ? 'NULL' : $db->getPdo()->quote((string) $v), (array) $row);
                $out .= "INSERT INTO `$t` VALUES (".implode(',', $vals).");\n";
            }
        }
        if ($driver === 'mysql' || $driver === 'mariadb') {
            $out .= "SET FOREIGN_KEY_CHECKS=1;\n";
        }

        return $out;
    }
}
