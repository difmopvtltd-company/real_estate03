const { Pool, types } = require("pg");
require("dotenv").config();

// Parse PostgreSQL INT8 (e.g. COUNT(*)) as JS numbers to match mysql2 behavior
types.setTypeParser(20, (val) => parseInt(val, 10));

const buildPoolConfig = () => {
  const connectionString = process.env.DATABASE_URL;
  if (connectionString) {
    const isLocal =
      connectionString.includes("localhost") ||
      connectionString.includes("127.0.0.1");
    return {
      connectionString,
      ssl: isLocal ? false : { rejectUnauthorized: false },
      max: 10,
      idleTimeoutMillis: 30000,
      connectionTimeoutMillis: 10000,
    };
  }

  return {
    host: process.env.PGHOST || process.env.DB_HOST,
    user: process.env.PGUSER || process.env.DB_USER,
    password: process.env.PGPASSWORD || process.env.DB_PASSWORD,
    database: process.env.PGDATABASE || process.env.DB_NAME,
    port: Number(process.env.PGPORT || process.env.DB_PORT) || 5432,
    ssl: { rejectUnauthorized: false },
    max: 10,
    idleTimeoutMillis: 30000,
    connectionTimeoutMillis: 10000,
  };
};

const pgPool = new Pool(buildPoolConfig());

/**
 * Convert MySQL-style `?` placeholders into PostgreSQL `$1, $2, ...` placeholders
 * while ignoring `?` inside string literals, quoted identifiers, and comments.
 */
const convertPlaceholders = (sql) => {
  let out = "";
  let idx = 0;
  let inSingle = false;
  let inDouble = false;
  let inLineComment = false;
  let inBlockComment = false;

  for (let i = 0; i < sql.length; i++) {
    const ch = sql[i];
    const next = sql[i + 1];

    if (inLineComment) {
      out += ch;
      if (ch === "\n") inLineComment = false;
      continue;
    }

    if (inBlockComment) {
      out += ch;
      if (ch === "*" && next === "/") {
        out += "/";
        i++;
        inBlockComment = false;
      }
      continue;
    }

    if (!inSingle && !inDouble) {
      if (ch === "-" && next === "-") {
        out += "--";
        i++;
        inLineComment = true;
        continue;
      }
      if (ch === "/" && next === "*") {
        out += "/*";
        i++;
        inBlockComment = true;
        continue;
      }
    }

    if (ch === "'" && !inDouble) {
      if (inSingle && next === "'") {
        out += "''";
        i++;
        continue;
      }
      if (inSingle && sql[i - 1] === "\\") {
        out += ch;
        continue;
      }
      inSingle = !inSingle;
      out += ch;
      continue;
    }

    if (ch === '"' && !inSingle) {
      inDouble = !inDouble;
      out += ch;
      continue;
    }

    if (ch === "?" && !inSingle && !inDouble) {
      idx += 1;
      out += `$${idx}`;
      continue;
    }

    out += ch;
  }

  return out;
};

const prepareSql = (rawSql) => {
  const trimmed = rawSql.trim().replace(/;+\s*$/, "");
  const converted = convertPlaceholders(trimmed);
  const firstWordMatch = converted.match(/^(?:\/\*[\s\S]*?\*\/\s*|--[^\n]*\n\s*)*([A-Za-z]+)/);
  const command = firstWordMatch ? firstWordMatch[1].toUpperCase() : "";
  const hasReturning = /\bRETURNING\b/i.test(converted);

  if (command === "INSERT" && !hasReturning) {
    return {
      text: `${converted} RETURNING *`,
      isMutation: true,
      explicitReturning: false,
    };
  }

  const isMutation = command === "INSERT" || command === "UPDATE" || command === "DELETE";
  return {
    text: converted,
    isMutation,
    explicitReturning: hasReturning,
  };
};

const runQuery = async (executor, sql, params = []) => {
  const { text, isMutation, explicitReturning } = prepareSql(sql);
  const normalizedParams = Array.isArray(params) ? params : [];
  const res = await executor.query(text, normalizedParams);

  if (isMutation && !explicitReturning) {
    const resultMeta = {
      insertId: res.rows?.[0]?.id ?? null,
      affectedRows: res.rowCount ?? 0,
      rowCount: res.rowCount ?? 0,
      rows: res.rows || [],
    };
    return [resultMeta, res.fields];
  }

  return [res.rows, res.fields];
};

const pool = {
  execute: (sql, params = []) => runQuery(pgPool, sql, params),
  query: (sql, params = []) => runQuery(pgPool, sql, params),
  getConnection: async () => {
    const client = await pgPool.connect();
    return {
      execute: (sql, params = []) => runQuery(client, sql, params),
      query: (sql, params = []) => runQuery(client, sql, params),
      beginTransaction: async () => {
        await client.query("BEGIN");
      },
      commit: async () => {
        await client.query("COMMIT");
      },
      rollback: async () => {
        await client.query("ROLLBACK");
      },
      release: () => client.release(),
    };
  },
  end: () => pgPool.end(),
  rawPool: pgPool,
};

const testDatabaseConnection = async () => {
  try {
    const [rows] = await pool.query("SELECT current_database() AS db");
    console.log("PostgreSQL Database Connected");
    console.log("Database:", rows[0]?.db);
  } catch (error) {
    console.error("PostgreSQL Database Connection Failed:");
    console.error(error.message);
  }
};

module.exports = {
  pool,
  testDatabaseConnection,
};
