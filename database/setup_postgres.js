const fs = require("fs");
const path = require("path");
const { Pool } = require("pg");

require("dotenv").config({ path: path.join(__dirname, "../backend/.env") });

async function setupPostgres() {
  if (!process.env.DATABASE_URL) {
    throw new Error("DATABASE_URL is not configured.");
  }

  const pool = new Pool({
    connectionString: process.env.DATABASE_URL,
    ssl: process.env.DATABASE_URL.includes("localhost")
      ? false
      : { rejectUnauthorized: false },
  });

  const client = await pool.connect();

  try {
    console.log("Applying PostgreSQL schema...");
    const schemaSql = fs.readFileSync(
      path.join(__dirname, "schema.postgres.sql"),
      "utf8"
    );
    await client.query(schemaSql);
    console.log("Schema applied successfully.");

    await client.query("BEGIN");

    // 1. Seed users (idempotent, password = Demo@123)
    await client.query(`
      INSERT INTO users (id, name, email, password, phone, role)
      VALUES
        (1, 'Admin User', 'admin@realestate.com', '$2b$10$Xb97lG0KOhLN2ShmjWUUreAO3pGIzy9LbiRegIlzZDJylwIDbHc8m', '+91 9000000001', 'admin'),
        (2, 'John Agent', 'john@realestate.com', '$2b$10$Xb97lG0KOhLN2ShmjWUUreAO3pGIzy9LbiRegIlzZDJylwIDbHc8m', '+91 9000000002', 'agent'),
        (3, 'Demo User', 'user@realestate.com', '$2b$10$Xb97lG0KOhLN2ShmjWUUreAO3pGIzy9LbiRegIlzZDJylwIDbHc8m', '+91 9000000003', 'user'),
        (4, 'Demo Workspace Admin', 'demo@realestate.com', '$2b$10$Xb97lG0KOhLN2ShmjWUUreAO3pGIzy9LbiRegIlzZDJylwIDbHc8m', '+91 9000000004', 'admin')
      ON CONFLICT (email) DO NOTHING;
    `);

    // 2. Seed agent (idempotent only if agents table is empty)
    await client.query(`
      INSERT INTO agents (id, user_id, agency_name, bio, experience, location)
      SELECT 1, 2, 'Prime Properties', 'Professional real estate agent helping clients find residential and commercial properties.', 5, 'Surat'
      WHERE NOT EXISTS (SELECT 1 FROM agents WHERE id = 1);
    `);

    // 3. Seed properties (idempotent if empty)
    await client.query(`
      INSERT INTO properties (
        id, agent_id, title, description, property_type, listing_type,
        price, bedrooms, bathrooms, area, address, city, state, country, status, featured
      )
      SELECT * FROM (VALUES
        (1, 1, 'Modern 3 BHK Apartment', 'Beautiful modern apartment with spacious rooms, parking and excellent city connectivity.', 'Apartment', 'Sale', 7500000, 3, 2, 1450, 'Vesu Main Road', 'Surat', 'Gujarat', 'India', 'Available', TRUE),
        (2, 1, 'Luxury 4 BHK Villa', 'Premium independent villa with modern interiors, private parking and garden.', 'Villa', 'Sale', 12500000, 4, 3, 2800, 'Adajan', 'Surat', 'Gujarat', 'India', 'Available', TRUE),
        (3, 1, 'Commercial Office Space', 'Fully furnished commercial office suitable for startups and professional businesses.', 'Office', 'Rent', 45000, 0, 2, 1200, 'Ring Road', 'Surat', 'Gujarat', 'India', 'Rented', FALSE),
        (4, 1, '2 BHK Family Apartment', 'Comfortable apartment located near schools, shopping areas and public transport.', 'Apartment', 'Rent', 22000, 2, 2, 1100, 'Pal', 'Surat', 'Gujarat', 'India', 'Available', FALSE),
        (5, 1, 'Premium 3 BHK Flat', 'Spacious premium apartment with modern kitchen, balcony and covered parking.', 'Apartment', 'Sale', 6800000, 3, 2, 1550, 'Piplod', 'Surat', 'Gujarat', 'India', 'Available', TRUE),
        (6, 1, 'Elegant 5 BHK Villa', 'Large luxury villa with landscaped garden, spacious bedrooms and private parking.', 'Villa', 'Sale', 18500000, 5, 4, 3600, 'City Light', 'Surat', 'Gujarat', 'India', 'Available', TRUE),
        (7, 1, 'Affordable 1 BHK Apartment', 'Affordable and well-connected apartment ideal for individuals and small families.', 'Apartment', 'Sale', 3200000, 1, 1, 750, 'Katargam', 'Surat', 'Gujarat', 'India', 'Available', FALSE),
        (8, 1, 'Retail Shop Space', 'Prime commercial shop located in a busy market area with excellent customer visibility.', 'Shop', 'Rent', 35000, 0, 1, 650, 'Varachha Road', 'Surat', 'Gujarat', 'India', 'Available', FALSE),
        (9, 1, 'Spacious 4 BHK Residence', 'Well-designed family residence with large living spaces and modern amenities.', 'Apartment', 'Sale', 9800000, 4, 3, 2200, 'Athwa', 'Surat', 'Gujarat', 'India', 'Sold', TRUE),
        (10, 1, 'Corporate Office Building', 'Modern commercial office building suitable for corporate companies and businesses.', 'Office', 'Sale', 22000000, 0, 4, 4200, 'Dumas Road', 'Surat', 'Gujarat', 'India', 'Available', TRUE)
      ) AS v(id, agent_id, title, description, property_type, listing_type, price, bedrooms, bathrooms, area, address, city, state, country, status, featured)
      WHERE NOT EXISTS (SELECT 1 FROM properties);
    `);

    // 4. Seed property images (idempotent if empty)
    await client.query(`
      INSERT INTO property_images (id, property_id, image_url, is_primary)
      SELECT * FROM (VALUES
        (1, 1, 'https://images.unsplash.com/photo-1600607687939-ce8a6c25118c', TRUE),
        (2, 2, 'https://images.unsplash.com/photo-1600585154340-be6161a56a0c', TRUE),
        (3, 3, 'https://images.unsplash.com/photo-1497366754035-f200968a6e72', TRUE),
        (4, 4, 'https://images.unsplash.com/photo-1600566753190-17f0baa2a6c3', TRUE),
        (5, 5, 'https://images.unsplash.com/photo-1600607687920-4e2a09cf159d', TRUE),
        (6, 6, 'https://images.unsplash.com/photo-1600047509807-ba8f99d2cdde', TRUE),
        (7, 7, 'https://images.unsplash.com/photo-1600585154526-990dced4db0d', TRUE),
        (8, 8, 'https://images.unsplash.com/photo-1497366811353-6870744d04b2', TRUE),
        (9, 9, 'https://images.unsplash.com/photo-1600607688969-a5bfcd646154', TRUE),
        (10, 10, 'https://images.unsplash.com/photo-1497366216548-37526070297c', TRUE)
      ) AS v(id, property_id, image_url, is_primary)
      WHERE NOT EXISTS (SELECT 1 FROM property_images);
    `);

    // 5. Enterprise reference data (idempotent)
    await client.query(`
      INSERT INTO finance_accounts (account_code, account_name, account_type, balance)
      VALUES
        ('1000', 'Bank Operating Account', 'Asset', 0.00),
        ('1010', 'Client Escrow / Token Account', 'Asset', 0.00),
        ('1100', 'Accounts Receivable', 'Asset', 0.00),
        ('2000', 'Accounts Payable', 'Liability', 0.00),
        ('2010', 'Accrued Agent Commissions', 'Liability', 0.00),
        ('3000', 'Retained Earnings', 'Equity', 0.00),
        ('4000', 'Brokerage Commission Income', 'Revenue', 0.00),
        ('4010', 'Property Management & Inspection Fees', 'Revenue', 0.00),
        ('5000', 'Marketing & Advertising Expenses', 'Expense', 0.00),
        ('5010', 'Office & Operational Expenses', 'Expense', 0.00),
        ('5020', 'Legal & Regulatory Compliance Expenses', 'Expense', 0.00)
      ON CONFLICT (account_code) DO NOTHING;
    `);

    await client.query(`
      INSERT INTO organizations (id, name, slug, logo_url, tax_id, primary_phone, primary_email, currency, fiscal_year_start, settings)
      VALUES (
        1,
        'EstateElite Enterprise Global',
        'estate-elite',
        'https://images.unsplash.com/photo-1560518883-ce09059eeffa?w=100',
        'GSTIN24AAACE0123M1Z5',
        '+91 98765 43210',
        'enterprise@estateelite.com',
        'INR',
        'April',
        '{"theme": "dark", "autoAssignLeads": true, "defaultCommissionRate": 2.0}'::jsonb
      )
      ON CONFLICT (slug) DO NOTHING;
    `);

    await client.query(`
      INSERT INTO roles (id, role_name, description, is_system)
      VALUES
        (1, 'Administrator', 'Full unrestricted enterprise control', TRUE),
        (2, 'Branch Manager', 'Regional branch manager with oversight on agents & deals', TRUE),
        (3, 'Listing Agent', 'Real estate broker handling properties, inquiries & deals', TRUE),
        (4, 'Finance Controller', 'Access to transaction ledgers, invoicing & P&L reports', TRUE),
        (5, 'Legal Counsel', 'Access to agreement drafting, e-signatures & compliance', TRUE)
      ON CONFLICT (role_name) DO NOTHING;
    `);

    await client.query(`
      INSERT INTO branches (id, name, code, address, city, state, phone, is_active)
      VALUES
        (1, 'Surat Central Hub', 'BR-SURAT-01', 'Ring Road Business Centre', 'Surat', 'Gujarat', '+91 261 223344', TRUE),
        (2, 'Ahmedabad Corporate Hub', 'BR-AHM-02', 'SG Highway Tech Park', 'Ahmedabad', 'Gujarat', '+91 79 234567', TRUE)
      ON CONFLICT (code) DO NOTHING;
    `);

    await client.query(`
      INSERT INTO legal_templates (id, template_name, agreement_type, template_body)
      SELECT * FROM (VALUES
        (1, 'Standard Residential Sale Agreement', 'Sale_Deed', E'AGREEMENT TO SELL\n\nThis Agreement is made between the Seller and Buyer for the sale of {{property_title}} located at {{property_address}}, {{property_city}} for the agreed consideration of INR {{agreed_price}}.\n\n1. The Buyer has deposited an advance token of INR {{token_amount}}.\n2. The balance payment will follow milestone schedule.\n3. Possession shall be delivered upon clear title transfer.'),
        (2, 'Standard Commercial Lease Agreement', 'Lease_Agreement', E'COMMERCIAL LEASE CONTRACT\n\nThis Lease Contract is executed between the Lessor and Lessee for premises {{property_title}} at {{property_address}}.\n\n1. The lease shall commence on {{start_date}} for an initial term of 36 months.\n2. The monthly lease rental is INR {{agreed_price}}.\n3. Maintenance and utility charges are payable separately.')
      ) AS v(id, template_name, agreement_type, template_body)
      WHERE NOT EXISTS (SELECT 1 FROM legal_templates);
    `);

    await client.query(`
      INSERT INTO location_market_stats (city, locality, avg_price_sqft, price_growth_yoy, rental_yield_avg, demand_score)
      VALUES
        ('Surat', 'Vesu', 5200.00, 8.40, 4.50, 88),
        ('Surat', 'Adajan', 4400.00, 6.20, 4.10, 80),
        ('Surat', 'Piplod', 6100.00, 9.10, 4.80, 92),
        ('Ahmedabad', 'SG Highway', 6800.00, 10.50, 5.20, 95),
        ('Mumbai', 'Bandra West', 28000.00, 5.80, 3.20, 90)
      ON CONFLICT (city, locality) DO NOTHING;
    `);

    // 6. Seed SaaS plans
    await client.query(`
      INSERT INTO saas_plans (slug, name, tagline, price_monthly, price_yearly, currency, max_properties, max_agents, features, is_popular)
      VALUES
        (
          'starter',
          'Starter',
          'Ideal for independent brokers and boutique listings',
          0,
          0,
          'INR',
          5,
          5,
          '["Up to 5 active property listings","Up to 5 agent seats","Standard lead inquiry forms","Basic property photo gallery","Standard email support"]'::jsonb,
          FALSE
        ),
        (
          'pro',
          'Professional Agency',
          'High-velocity growth suite for growing brokerages',
          2499.00,
          24990.00,
          'INR',
          50,
          5,
          '["Up to 50 active property listings","Up to 5 agent seats","Full CRM Pipeline with Kanban board","Deal escrow & milestone tracking","Digital legal contracts & e-signatures","Automated commission calculation","Priority agency badge & support"]'::jsonb,
          TRUE
        ),
        (
          'enterprise',
          'Enterprise Elite',
          'Unrestricted enterprise scale for real estate conglomerates',
          7999.00,
          79990.00,
          'INR',
          -1,
          -1,
          '["Unlimited property listings","Unlimited agent/broker seats","AI Buyer-Property Match & NL Search","Multi-branch management & territories","Advanced Financial P&L & Chart of Accounts","Developer API Keys & Webhook events","Executive BI Analytics & Audit Logs","Custom brand styling & dedicated SLA"]'::jsonb,
          FALSE
        )
      ON CONFLICT (slug) DO NOTHING;
    `);

    // 7. Reset sequences for tables with explicit IDs
    const seqTables = [
      "users",
      "agents",
      "properties",
      "property_images",
      "organizations",
      "roles",
      "branches",
      "legal_templates",
    ];
    for (const tbl of seqTables) {
      await client.query(
        `SELECT setval(pg_get_serial_sequence($1, 'id'), COALESCE((SELECT MAX(id) FROM ${tbl}), 1), (SELECT COUNT(*) > 0 FROM ${tbl}))`,
        [tbl]
      );
    }

    await client.query("COMMIT");
    console.log("Seed data and sequences verified successfully.");
  } catch (err) {
    await client.query("ROLLBACK").catch(() => {});
    throw err;
  } finally {
    client.release();
    await pool.end();
  }
}

setupPostgres().catch((err) => {
  console.error("PostgreSQL setup failed:", err);
  process.exit(1);
});
