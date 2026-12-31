<?php
	// Establish a MySQL connection from environment configuration.
	$db_host = getenv('CIV_DB_HOST');
	$db_user = getenv('CIV_DB_USER');
	$db_password = getenv('CIV_DB_PASSWORD');
	$db_name = getenv('CIV_DB_NAME');
	if (!$db_host || !$db_user || $db_password === false || !$db_name) {
		die('Database configuration is missing.');
	}

	$mysqli = new mysqli($db_host, $db_user, $db_password, $db_name);
	if ($mysqli->connect_error) {
		error_log('Database connection failed: ' . $mysqli->connect_error);
		die('Database connection failed.');
	}
	mysqli_set_charset($mysqli, 'utf8mb4');
?>
