<?php

namespace App\Console\Commands;

use App\Services\Exams\ExamBundle;
use App\Services\Exams\ExamImporter;
use App\Services\Exams\ExamSource;
use App\Services\Exams\InvalidExamFile;
use Illuminate\Console\Command;
use Symfony\Component\Finder\Finder;
use Throwable;

/** Loads every exam file in one folder: questions, exam PDF and solutions PDF. Safe to run again. */
class SeedExams extends Command
{
    protected $signature = 'dugsi:seed-exams
        {path? : One exam zip, a big zip with several of them, or a folder with exam zips. Without it: the exams folder of the repository}
        {--premium : Make quizzes that are new Premium. Quizzes already there keep what the admin chose}';

    protected $description = 'Load exams from their zip files: questions, exam PDF and solutions PDF. Run it again after a correction; it makes no copies.';

    public function handle(ExamImporter $importer, ExamBundle $bundle): int
    {
        $path = rtrim($this->argument('path') ?: config('dugsi.exams_folder'), '/');
        if (! file_exists($path)) {
            $this->error("$path was not found.");
            $this->line($this->argument('path')
                ? 'Check the name and try again.'
                : 'Update the server first (App > Update in the admin): the exam zips come with the update.');

            return self::FAILURE;
        }
        $files = self::files($path);
        if ($files === []) {
            $this->error("There are no exam zips in $path.");
            $this->line('Put one zip for each exam there (for example maths-2025.zip), then run this command again.');

            return self::FAILURE;
        }

        $failed = 0;
        foreach ($files as $file) {
            $name = basename($file) === 'quiz.json' ? basename(dirname($file)) : basename($file);
            try {
                if ($several = ExamSource::several($file)) {
                    foreach ($bundle->import($several, (bool) $this->option('premium'))['rows'] as $row) {
                        if ($row['ok']) {
                            $this->info("{$row['name']}: {$row['text']}");
                        } else {
                            $failed++;
                            $this->problems("$name, {$row['name']}", $row['problems']);
                        }
                    }

                    continue;
                }
                $r = $importer->import(basename($file) === 'quiz.json' ? dirname($file) : $file, premium: (bool) $this->option('premium'));
                $this->info("{$r->exam->title()} ({$r->exam->subject->grade->name}): {$r->summary()}");
            } catch (InvalidExamFile $e) {
                $failed++;
                $this->problems($name, $e->problems);
            } catch (Throwable $e) {
                report($e);
                $failed++;
                $this->error("$name: not loaded. {$e->getMessage()}");
            }
        }
        if ($failed) {
            $this->line('');
            $this->error($failed === 1 ? '1 file was not loaded. Correct it and run the command again.' : "$failed files were not loaded. Correct them and run the command again.");
        }

        return $failed ? self::FAILURE : self::SUCCESS;
    }

    /** @param list<string> $problems */
    private function problems(string $name, array $problems): void
    {
        $this->error("$name: not loaded.");
        foreach (array_slice($problems, 0, 20) as $problem) {
            $this->line("  - $problem");
        }
        if (count($problems) > 20) {
            $this->line('  - and '.(count($problems) - 20).' more.');
        }
    }

    /**
     * The zips of a folder, and its unzipped exams (a folder with a quiz.json). An exam that is there
     * both ways is loaded from its zip only.
     *
     * @return list<string>
     */
    private static function files(string $path): array
    {
        if (! is_dir($path)) {
            return [$path];
        }
        $zips = $folders = [];
        foreach (Finder::create()->files()->in($path)->exclude('__MACOSX')->depth('< 3')->name(['/\.zip$/i', 'quiz.json'])->sortByName(true) as $f) {
            if ($f->getFilename() === 'quiz.json') {
                $folders[] = $f->getPathname();
            } else {
                $zips[] = $f->getPathname();
            }
        }
        $zipped = array_map(fn ($z) => strtolower(pathinfo($z, PATHINFO_FILENAME)), $zips);
        $folders = array_filter($folders, fn ($q) => ! in_array(strtolower(basename(dirname($q))), $zipped, true));
        $all = [...$zips, ...$folders];
        natcasesort($all);

        return array_values($all);
    }
}
