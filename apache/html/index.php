<?php
// Apache + PHP practice page
// Access at http://localhost:8082
?>
<!DOCTYPE html>
<html>
<head>
    <title>SysAdmin Lab — Apache + PHP</title>
    <style>
        body { font-family: Arial, sans-serif; background: #1a1a2e; color: #eee; padding: 40px; }
        h1   { color: #e94560; }
        .box { background: #16213e; padding: 20px; border-radius: 8px; margin: 20px 0; }
        table { width: 100%; border-collapse: collapse; }
        td, th { padding: 8px; border: 1px solid #0f3460; text-align: left; }
        th { background: #0f3460; color: #00d4aa; }
    </style>
</head>
<body>
    <h1>Apache + PHP Lab Server</h1>

    <div class="box">
        <h2>PHP Info Summary</h2>
        <table>
            <tr><th>Setting</th><th>Value</th></tr>
            <tr><td>PHP Version</td><td><?php echo PHP_VERSION; ?></td></tr>
            <tr><td>Server Software</td><td><?php echo $_SERVER['SERVER_SOFTWARE']; ?></td></tr>
            <tr><td>Document Root</td><td><?php echo $_SERVER['DOCUMENT_ROOT']; ?></td></tr>
            <tr><td>Server Address</td><td><?php echo $_SERVER['SERVER_ADDR']; ?></td></tr>
            <tr><td>Memory Limit</td><td><?php echo ini_get('memory_limit'); ?></td></tr>
        </table>
    </div>

    <div class="box">
        <h2>Database Connection Test</h2>
        <?php
        // Test MariaDB connection
        $conn = @new mysqli('mariadb', 'dbuser', 'dbpass123', 'practicedb');
        if ($conn->connect_error) {
            echo "<p style='color:#e94560'>MariaDB: Connection failed — " . $conn->connect_error . "</p>";
        } else {
            echo "<p style='color:#00d4aa'>MariaDB: Connected successfully</p>";
            $conn->close();
        }

        // Test PostgreSQL connection
        $pg = @pg_connect("host=postgresql dbname=practicedb user=pguser password=pgpass123");
        if (!$pg) {
            echo "<p style='color:#e94560'>PostgreSQL: Connection failed</p>";
        } else {
            echo "<p style='color:#00d4aa'>PostgreSQL: Connected successfully</p>";
            pg_close($pg);
        }
        ?>
    </div>

    <div class="box">
        <h2>Practice Exercises</h2>
        <ul>
            <li>Enable mod_rewrite: <code>a2enmod rewrite && service apache2 restart</code></li>
            <li>Check Apache status: <code>service apache2 status</code></li>
            <li>View error log: <code>tail -f /var/log/apache2/error.log</code></li>
            <li>Create a virtual host in <code>/etc/apache2/sites-available/</code></li>
        </ul>
    </div>
</body>
</html>
