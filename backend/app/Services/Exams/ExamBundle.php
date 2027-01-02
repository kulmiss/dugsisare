<?php

namespace App\Services\Exams;

use Throwable;

/** Loads the exams of one big zip, one by one. Each is saved on its own: a bad one leaves the others as they are. */
class ExamBundle
{
    /** Seconds after which no new exam is started. Web servers stop a page that takes some minutes, and then nobody sees the result. */
    public const SECONDS = 60;

    public function __construct(private ExamImporter $importer) {}

    /**
     * @param  array<string, \Closure(): ExamSource>  $exams  from ExamSource::several()
     * @param  ?int  $seconds  null: no limit
     * @return array{rows: list<array{name:string, text:string, problems:list<string>, ok:bool}>, left: int} what happened with each, and how many did not get their turn
     */
    public function import(array $exams, bool $premium = false, ?int $seconds = null): array
    {
        $start = hrtime(true);
        $rows = $loaded = [];
        foreach ($exams as $name => $open) {
            if ($seconds !== null && $rows !== [] && (hrtime(true) - $start) / 1e9 >= $seconds) {
                break;
            }
            @set_time_limit(120); // for each exam, counted again from here
            $row = ['name' => (string) $name, 'text' => 'Not loaded', 'problems' => [], 'ok' => false];
            try {
                $r = $this->importer->import($open(), premium: $premium, loaded: $loaded);
                $loaded[] = $r->exam->id;
                $row = ['name' => "{$r->exam->title()} ({$r->exam->subject->grade->name})", 'text' => $r->summary(), 'problems' => [], 'ok' => true];
            } catch (InvalidExamFile $e) {
                $row['problems'] = $e->problems;
            } catch (Throwable $e) {
                report($e);
                $row['problems'] = ['The server could not save it. Load it again.'];
            }
            $rows[] = $row;
        }

        return ['rows' => $rows, 'left' => count($exams) - count($rows)];
    }
}
