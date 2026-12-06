<?php  // Moodle configuration. Values come from environment variables (see docker-compose.yml).

unset($CFG);
global $CFG;
$CFG = new stdClass();

// --- Database -----------------------------------------------------------------
$CFG->dbtype    = 'pgsql';
$CFG->dblibrary = 'native';
$CFG->dbhost    = getenv('DB_HOST') ?: 'db';
$CFG->dbname    = getenv('DB_NAME') ?: 'moodle';
$CFG->dbuser    = getenv('DB_USER') ?: 'moodle';
$CFG->dbpass    = getenv('DB_PASSWORD') ?: '';
$CFG->prefix    = getenv('DB_PREFIX') ?: 'mdl_';
$CFG->dboptions = [
    'dbpersist' => 0,
    'dbport'    => getenv('DB_PORT') ?: '5432',
    'dbsocket'  => '',
];

// --- Site ---------------------------------------------------------------------
$CFG->wwwroot  = rtrim(getenv('MOODLE_URL') ?: 'http://localhost:8080', '/');
$CFG->dataroot = '/var/www/moodledata';
$CFG->admin    = 'admin';
$CFG->directorypermissions = 02770;

// --- Security: this is a local, direct-access setup (no reverse proxy) --------------
$CFG->reverseproxy = false;
$CFG->sslproxy     = false;

// --- Debugging (uncomment while troubleshooting) --------------------------------
// @error_reporting(E_ALL | E_STRICT);
// @ini_set('display_errors', '1');
// $CFG->debug = (E_ALL | E_STRICT);
// $CFG->debugdisplay = 1;

// Moodle 5.1+ keeps its code in /public; older versions keep it in the root.
$moodlesetup = is_file(__DIR__ . '/public/lib/setup.php')
    ? __DIR__ . '/public/lib/setup.php'
    : __DIR__ . '/lib/setup.php';

require_once($moodlesetup); // There is no php closing tag in this file, it is intentional.
