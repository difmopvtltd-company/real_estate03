-- =====================================================================
-- REAL ESTATE PLATFORM — COMPLETE POSTGRESQL SCHEMA (PHASES 1–15 + SAAS)
-- Purely additive & idempotent (safe on shared databases).
-- =====================================================================

-- Shared trigger function for automatic updated_at maintenance
CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- ─────────────────────────────────────────────────────────────────────
-- CORE TABLES (PHASE 1)
-- ─────────────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS users (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(150) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    phone VARCHAR(30),
    role VARCHAR(20) NOT NULL DEFAULT 'user' CHECK (role IN ('admin', 'agent', 'user')),
    profile_image TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS agents (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL,
    agency_name VARCHAR(150),
    bio TEXT,
    experience INTEGER DEFAULT 0,
    location VARCHAR(150),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_agents_user
        FOREIGN KEY (user_id)
        REFERENCES users(id)
        ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS properties (
    id SERIAL PRIMARY KEY,
    agent_id INTEGER,
    title VARCHAR(200) NOT NULL,
    description TEXT,
    property_type VARCHAR(50),
    listing_type VARCHAR(50),
    price DECIMAL(15,2),
    bedrooms INTEGER DEFAULT 0,
    bathrooms INTEGER DEFAULT 0,
    area DECIMAL(10,2),
    address VARCHAR(255),
    city VARCHAR(100),
    state VARCHAR(100),
    country VARCHAR(100) DEFAULT 'India',
    latitude DECIMAL(10, 8),
    longitude DECIMAL(11, 8),
    status VARCHAR(20) DEFAULT 'Available' CHECK (status IN ('Available', 'Sold', 'Rented', 'Inactive')),
    featured BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_properties_agent
        FOREIGN KEY (agent_id)
        REFERENCES agents(id)
        ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_properties_status ON properties(status);
CREATE INDEX IF NOT EXISTS idx_properties_city ON properties(city);
CREATE INDEX IF NOT EXISTS idx_properties_type ON properties(property_type);
CREATE INDEX IF NOT EXISTS idx_properties_listing ON properties(listing_type);
CREATE INDEX IF NOT EXISTS idx_properties_price ON properties(price);
CREATE INDEX IF NOT EXISTS idx_properties_featured ON properties(featured);

CREATE TABLE IF NOT EXISTS property_images (
    id SERIAL PRIMARY KEY,
    property_id INTEGER NOT NULL,
    image_url TEXT NOT NULL,
    is_primary BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_property_images_property
        FOREIGN KEY (property_id)
        REFERENCES properties(id)
        ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS property_documents (
    id SERIAL PRIMARY KEY,
    property_id INTEGER NOT NULL,
    title VARCHAR(200) NOT NULL,
    document_type VARCHAR(100) NOT NULL DEFAULT 'Other',
    original_filename VARCHAR(255) NOT NULL,
    file_path VARCHAR(255) NOT NULL,
    file_size INTEGER NOT NULL CHECK (file_size >= 0),
    mime_type VARCHAR(100) NOT NULL,
    issue_date DATE NULL,
    expiry_date DATE NULL,
    uploaded_by INTEGER NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_property_documents_property
        FOREIGN KEY (property_id)
        REFERENCES properties(id)
        ON DELETE CASCADE,

    CONSTRAINT fk_property_documents_user
        FOREIGN KEY (uploaded_by)
        REFERENCES users(id)
        ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_property_documents_property ON property_documents(property_id);
CREATE INDEX IF NOT EXISTS idx_property_documents_type ON property_documents(document_type);
CREATE INDEX IF NOT EXISTS idx_property_documents_uploaded_by ON property_documents(uploaded_by);
CREATE INDEX IF NOT EXISTS idx_property_documents_expiry ON property_documents(expiry_date);

-- ─────────────────────────────────────────────────────────────────────
-- PHASE 2: OPERATIONS, AUDIT & SAVED COLLECTIONS
-- ─────────────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS property_verifications (
    id SERIAL PRIMARY KEY,
    property_id INTEGER NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'Pending' CHECK (status IN ('Pending', 'Verified', 'Rejected')),
    verified_by INTEGER NULL,
    verification_date TIMESTAMP NULL,
    notes TEXT NULL,
    ownership_document_id INTEGER NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_verifications_property FOREIGN KEY (property_id) REFERENCES properties(id) ON DELETE CASCADE,
    CONSTRAINT fk_verifications_user FOREIGN KEY (verified_by) REFERENCES users(id) ON DELETE SET NULL,
    CONSTRAINT fk_verifications_document FOREIGN KEY (ownership_document_id) REFERENCES property_documents(id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_verifications_property ON property_verifications(property_id);
CREATE INDEX IF NOT EXISTS idx_verifications_status ON property_verifications(status);

CREATE TABLE IF NOT EXISTS property_verification_history (
    id SERIAL PRIMARY KEY,
    property_id INTEGER NOT NULL,
    status VARCHAR(20) NOT NULL CHECK (status IN ('Pending', 'Verified', 'Rejected')),
    notes TEXT NULL,
    verified_by INTEGER NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_verif_hist_property FOREIGN KEY (property_id) REFERENCES properties(id) ON DELETE CASCADE,
    CONSTRAINT fk_verif_hist_user FOREIGN KEY (verified_by) REFERENCES users(id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_verif_hist_property ON property_verification_history(property_id);

CREATE TABLE IF NOT EXISTS property_checklists (
    id SERIAL PRIMARY KEY,
    property_id INTEGER NOT NULL,
    item_key VARCHAR(50) NOT NULL,
    item_label VARCHAR(150) NOT NULL,
    is_completed BOOLEAN NOT NULL DEFAULT FALSE,
    completed_by INTEGER NULL,
    completed_at TIMESTAMP NULL,
    notes TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_checklists_property FOREIGN KEY (property_id) REFERENCES properties(id) ON DELETE CASCADE,
    CONSTRAINT fk_checklists_user FOREIGN KEY (completed_by) REFERENCES users(id) ON DELETE SET NULL,
    CONSTRAINT uk_property_checklist_item UNIQUE (property_id, item_key)
);

CREATE INDEX IF NOT EXISTS idx_checklists_property ON property_checklists(property_id);

CREATE TABLE IF NOT EXISTS property_inspections (
    id SERIAL PRIMARY KEY,
    property_id INTEGER NOT NULL,
    inspector_name VARCHAR(150) NOT NULL,
    inspection_type VARCHAR(100) NOT NULL DEFAULT 'Routine',
    scheduled_date TIMESTAMP NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'Scheduled' CHECK (status IN ('Scheduled', 'In Progress', 'Completed', 'Cancelled')),
    condition_rating VARCHAR(20) NULL CHECK (condition_rating IN ('Excellent', 'Good', 'Fair', 'Poor')),
    findings TEXT NULL,
    notes TEXT NULL,
    document_id INTEGER NULL,
    created_by INTEGER NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_inspections_property FOREIGN KEY (property_id) REFERENCES properties(id) ON DELETE CASCADE,
    CONSTRAINT fk_inspections_creator FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_inspections_document FOREIGN KEY (document_id) REFERENCES property_documents(id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_inspections_property ON property_inspections(property_id);
CREATE INDEX IF NOT EXISTS idx_inspections_status ON property_inspections(status);
CREATE INDEX IF NOT EXISTS idx_inspections_scheduled ON property_inspections(scheduled_date);

CREATE TABLE IF NOT EXISTS property_maintenance (
    id SERIAL PRIMARY KEY,
    property_id INTEGER NOT NULL,
    title VARCHAR(200) NOT NULL,
    description TEXT NULL,
    category VARCHAR(100) NOT NULL DEFAULT 'General',
    priority VARCHAR(20) NOT NULL DEFAULT 'Medium' CHECK (priority IN ('Low', 'Medium', 'High', 'Urgent')),
    status VARCHAR(20) NOT NULL DEFAULT 'Open' CHECK (status IN ('Open', 'Assigned', 'In Progress', 'On Hold', 'Completed', 'Cancelled')),
    assigned_to VARCHAR(150) NULL,
    estimated_cost DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    actual_cost DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    scheduled_date DATE NULL,
    completed_date DATE NULL,
    notes TEXT NULL,
    created_by INTEGER NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_maintenance_property FOREIGN KEY (property_id) REFERENCES properties(id) ON DELETE CASCADE,
    CONSTRAINT fk_maintenance_creator FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_maintenance_property ON property_maintenance(property_id);
CREATE INDEX IF NOT EXISTS idx_maintenance_status ON property_maintenance(status);
CREATE INDEX IF NOT EXISTS idx_maintenance_priority ON property_maintenance(priority);
CREATE INDEX IF NOT EXISTS idx_maintenance_category ON property_maintenance(category);

CREATE TABLE IF NOT EXISTS property_lifecycle_transitions (
    id SERIAL PRIMARY KEY,
    property_id INTEGER NOT NULL,
    from_state VARCHAR(50) NULL,
    to_state VARCHAR(50) NOT NULL,
    notes TEXT NULL,
    changed_by INTEGER NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_lifecycle_property FOREIGN KEY (property_id) REFERENCES properties(id) ON DELETE CASCADE,
    CONSTRAINT fk_lifecycle_user FOREIGN KEY (changed_by) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_lifecycle_property ON property_lifecycle_transitions(property_id);
CREATE INDEX IF NOT EXISTS idx_lifecycle_created ON property_lifecycle_transitions(created_at);

CREATE TABLE IF NOT EXISTS property_audit_logs (
    id SERIAL PRIMARY KEY,
    property_id INTEGER NULL,
    user_id INTEGER NOT NULL,
    user_name VARCHAR(150) NOT NULL,
    user_role VARCHAR(50) NOT NULL,
    action VARCHAR(100) NOT NULL,
    entity VARCHAR(100) NOT NULL,
    entity_id INTEGER NULL,
    details JSONB NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_audit_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_audit_property ON property_audit_logs(property_id);
CREATE INDEX IF NOT EXISTS idx_audit_user ON property_audit_logs(user_id);
CREATE INDEX IF NOT EXISTS idx_audit_action ON property_audit_logs(action);
CREATE INDEX IF NOT EXISTS idx_audit_created ON property_audit_logs(created_at);

CREATE TABLE IF NOT EXISTS saved_properties (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL,
    property_id INTEGER NOT NULL,
    personal_notes TEXT NULL,
    tags VARCHAR(255) NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_saved_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_saved_property FOREIGN KEY (property_id) REFERENCES properties(id) ON DELETE CASCADE,
    CONSTRAINT uk_user_saved_property UNIQUE (user_id, property_id)
);

CREATE INDEX IF NOT EXISTS idx_saved_user ON saved_properties(user_id);
CREATE INDEX IF NOT EXISTS idx_saved_property ON saved_properties(property_id);

CREATE TABLE IF NOT EXISTS saved_searches (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL,
    search_name VARCHAR(150) NOT NULL,
    filters JSONB NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_searches_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_searches_user ON saved_searches(user_id);

CREATE TABLE IF NOT EXISTS property_collections (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL,
    name VARCHAR(150) NOT NULL,
    description TEXT NULL,
    color VARCHAR(30) NOT NULL DEFAULT '#3b82f6',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_collections_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_collections_user ON property_collections(user_id);

CREATE TABLE IF NOT EXISTS property_collection_items (
    id SERIAL PRIMARY KEY,
    collection_id INTEGER NOT NULL,
    property_id INTEGER NOT NULL,
    notes TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_collection_items_collection FOREIGN KEY (collection_id) REFERENCES property_collections(id) ON DELETE CASCADE,
    CONSTRAINT fk_collection_items_property FOREIGN KEY (property_id) REFERENCES properties(id) ON DELETE CASCADE,
    CONSTRAINT uk_collection_item UNIQUE (collection_id, property_id)
);

CREATE INDEX IF NOT EXISTS idx_collection_items_collection ON property_collection_items(collection_id);
CREATE INDEX IF NOT EXISTS idx_collection_items_property ON property_collection_items(property_id);

-- ─────────────────────────────────────────────────────────────────────
-- PHASE 3: LEADS & CRM ENTERPRISE
-- ─────────────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS crm_leads (
    id SERIAL PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    email VARCHAR(150) NOT NULL,
    phone VARCHAR(50) NULL,
    assigned_agent_id INTEGER NULL,
    property_id INTEGER NULL,
    budget_min DECIMAL(15,2) DEFAULT 0,
    budget_max DECIMAL(15,2) DEFAULT 0,
    preferred_type VARCHAR(50) DEFAULT 'Apartment',
    preferred_city VARCHAR(100) DEFAULT 'Surat',
    timeline VARCHAR(50) DEFAULT 'Within 3 Months',
    source VARCHAR(50) DEFAULT 'Website',
    status VARCHAR(30) DEFAULT 'New' CHECK (status IN ('New', 'Contacted', 'Qualified', 'Proposal', 'Negotiation', 'Won', 'Lost')),
    priority VARCHAR(20) DEFAULT 'Medium' CHECK (priority IN ('Low', 'Medium', 'High', 'Urgent')),
    score INTEGER DEFAULT 50,
    notes TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_crm_leads_agent FOREIGN KEY (assigned_agent_id) REFERENCES agents(id) ON DELETE SET NULL,
    CONSTRAINT fk_crm_leads_property FOREIGN KEY (property_id) REFERENCES properties(id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_crm_leads_status ON crm_leads(status);
CREATE INDEX IF NOT EXISTS idx_crm_leads_agent ON crm_leads(assigned_agent_id);
CREATE INDEX IF NOT EXISTS idx_crm_leads_score ON crm_leads(score);

CREATE TABLE IF NOT EXISTS crm_lead_activities (
    id SERIAL PRIMARY KEY,
    lead_id INTEGER NOT NULL,
    agent_id INTEGER NULL,
    activity_type VARCHAR(30) NOT NULL CHECK (activity_type IN ('Call', 'Email', 'Meeting', 'Note', 'Status_Change', 'Site_Visit')),
    summary VARCHAR(255) NOT NULL,
    details TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_crm_act_lead FOREIGN KEY (lead_id) REFERENCES crm_leads(id) ON DELETE CASCADE,
    CONSTRAINT fk_crm_act_agent FOREIGN KEY (agent_id) REFERENCES agents(id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_crm_act_lead ON crm_lead_activities(lead_id);

CREATE TABLE IF NOT EXISTS crm_follow_ups (
    id SERIAL PRIMARY KEY,
    lead_id INTEGER NOT NULL,
    agent_id INTEGER NULL,
    scheduled_at TIMESTAMP NOT NULL,
    reminder_type VARCHAR(20) DEFAULT 'Call' CHECK (reminder_type IN ('Call', 'Email', 'Meeting', 'Task')),
    agenda VARCHAR(255) NOT NULL,
    is_completed BOOLEAN DEFAULT FALSE,
    completed_at TIMESTAMP NULL,
    notes TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_crm_fup_lead FOREIGN KEY (lead_id) REFERENCES crm_leads(id) ON DELETE CASCADE,
    CONSTRAINT fk_crm_fup_agent FOREIGN KEY (agent_id) REFERENCES agents(id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_crm_fup_scheduled ON crm_follow_ups(scheduled_at);
CREATE INDEX IF NOT EXISTS idx_crm_fup_completed ON crm_follow_ups(is_completed);

-- ─────────────────────────────────────────────────────────────────────
-- PHASE 4: BROKER / AGENT ENTERPRISE
-- ─────────────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS agent_commissions (
    id SERIAL PRIMARY KEY,
    agent_id INTEGER NOT NULL,
    property_id INTEGER NULL,
    deal_id INTEGER NULL,
    deal_amount DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    commission_rate DECIMAL(5,2) NOT NULL DEFAULT 2.00,
    commission_amount DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    brokerage_share DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    agent_share DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    status VARCHAR(20) DEFAULT 'Accrued' CHECK (status IN ('Accrued', 'Approved', 'Paid', 'Cancelled')),
    approved_by INTEGER NULL,
    paid_at TIMESTAMP NULL,
    notes TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_comm_agent FOREIGN KEY (agent_id) REFERENCES agents(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_comm_agent ON agent_commissions(agent_id);
CREATE INDEX IF NOT EXISTS idx_comm_status ON agent_commissions(status);

CREATE TABLE IF NOT EXISTS agent_payouts (
    id SERIAL PRIMARY KEY,
    agent_id INTEGER NOT NULL,
    amount DECIMAL(12,2) NOT NULL,
    payment_method VARCHAR(50) DEFAULT 'Bank Transfer',
    transaction_ref VARCHAR(100) NULL,
    payout_date DATE NOT NULL,
    status VARCHAR(20) DEFAULT 'Processed' CHECK (status IN ('Pending', 'Processed', 'Failed')),
    notes TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_payout_agent FOREIGN KEY (agent_id) REFERENCES agents(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_payout_agent ON agent_payouts(agent_id);

CREATE TABLE IF NOT EXISTS agent_quotas (
    id SERIAL PRIMARY KEY,
    agent_id INTEGER NOT NULL,
    period_type VARCHAR(20) DEFAULT 'Monthly' CHECK (period_type IN ('Monthly', 'Quarterly', 'Annual')),
    period_label VARCHAR(50) NOT NULL,
    target_amount DECIMAL(15,2) NOT NULL DEFAULT 5000000.00,
    target_deals INTEGER NOT NULL DEFAULT 2,
    achieved_amount DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    achieved_deals INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_quota_agent FOREIGN KEY (agent_id) REFERENCES agents(id) ON DELETE CASCADE,
    CONSTRAINT uk_quota_agent_period UNIQUE (agent_id, period_label)
);

CREATE INDEX IF NOT EXISTS idx_quota_agent_period ON agent_quotas(agent_id, period_label);

CREATE TABLE IF NOT EXISTS agent_territories (
    id SERIAL PRIMARY KEY,
    agent_id INTEGER NOT NULL,
    city VARCHAR(100) NOT NULL,
    zone_name VARCHAR(100) NOT NULL,
    is_exclusive BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_terr_agent FOREIGN KEY (agent_id) REFERENCES agents(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_terr_city_zone ON agent_territories(city, zone_name);

-- ─────────────────────────────────────────────────────────────────────
-- PHASE 5: SALES & DEAL MANAGEMENT
-- ─────────────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS deals (
    id SERIAL PRIMARY KEY,
    property_id INTEGER NOT NULL,
    lead_id INTEGER NULL,
    buyer_name VARCHAR(150) NOT NULL,
    buyer_email VARCHAR(150) NULL,
    buyer_phone VARCHAR(50) NULL,
    agent_id INTEGER NULL,
    deal_title VARCHAR(200) NOT NULL,
    stage VARCHAR(30) DEFAULT 'Prospect' CHECK (stage IN ('Prospect', 'Offer_Made', 'Negotiation', 'Token_Received', 'Agreement_Signed', 'Closed', 'Cancelled')),
    agreed_price DECIMAL(15,2) NOT NULL,
    token_amount DECIMAL(12,2) DEFAULT 0.00,
    target_close_date DATE NULL,
    actual_close_date DATE NULL,
    notes TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_deals_property FOREIGN KEY (property_id) REFERENCES properties(id) ON DELETE RESTRICT,
    CONSTRAINT fk_deals_agent FOREIGN KEY (agent_id) REFERENCES agents(id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_deals_stage ON deals(stage);
CREATE INDEX IF NOT EXISTS idx_deals_agent ON deals(agent_id);
CREATE INDEX IF NOT EXISTS idx_deals_property ON deals(property_id);

CREATE TABLE IF NOT EXISTS deal_offers (
    id SERIAL PRIMARY KEY,
    deal_id INTEGER NOT NULL,
    property_id INTEGER NOT NULL,
    offered_by_name VARCHAR(150) NOT NULL,
    offered_by_role VARCHAR(20) DEFAULT 'Buyer' CHECK (offered_by_role IN ('Buyer', 'Seller', 'Agent')),
    offer_amount DECIMAL(15,2) NOT NULL,
    status VARCHAR(20) DEFAULT 'Pending' CHECK (status IN ('Pending', 'Accepted', 'Rejected', 'Countered')),
    counter_amount DECIMAL(15,2) NULL,
    terms TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_offers_deal FOREIGN KEY (deal_id) REFERENCES deals(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_offers_deal ON deal_offers(deal_id);

CREATE TABLE IF NOT EXISTS deal_milestones (
    id SERIAL PRIMARY KEY,
    deal_id INTEGER NOT NULL,
    milestone_name VARCHAR(150) NOT NULL,
    milestone_order INTEGER DEFAULT 1,
    due_date DATE NULL,
    amount DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    status VARCHAR(20) DEFAULT 'Pending' CHECK (status IN ('Pending', 'Due', 'Paid', 'Overdue')),
    paid_date DATE NULL,
    payment_reference VARCHAR(100) NULL,
    notes TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_milestones_deal FOREIGN KEY (deal_id) REFERENCES deals(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_milestones_deal ON deal_milestones(deal_id);

CREATE TABLE IF NOT EXISTS deal_cancellations (
    id SERIAL PRIMARY KEY,
    deal_id INTEGER NOT NULL,
    reason VARCHAR(255) NOT NULL,
    penalty_amount DECIMAL(12,2) DEFAULT 0.00,
    refund_amount DECIMAL(12,2) DEFAULT 0.00,
    processed_by INTEGER NULL,
    cancelled_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_cancel_deal FOREIGN KEY (deal_id) REFERENCES deals(id) ON DELETE CASCADE
);

-- ─────────────────────────────────────────────────────────────────────
-- PHASE 6: FINANCE & ACCOUNTING
-- ─────────────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS finance_accounts (
    id SERIAL PRIMARY KEY,
    account_code VARCHAR(20) NOT NULL UNIQUE,
    account_name VARCHAR(100) NOT NULL,
    account_type VARCHAR(20) NOT NULL CHECK (account_type IN ('Asset', 'Liability', 'Equity', 'Revenue', 'Expense')),
    balance DECIMAL(15,2) DEFAULT 0.00,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS finance_ledger_entries (
    id SERIAL PRIMARY KEY,
    transaction_ref VARCHAR(100) NOT NULL,
    deal_id INTEGER NULL,
    entry_date DATE NOT NULL,
    description VARCHAR(255) NOT NULL,
    account_id INTEGER NOT NULL,
    debit DECIMAL(15,2) DEFAULT 0.00,
    credit DECIMAL(15,2) DEFAULT 0.00,
    created_by INTEGER NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_ledger_account FOREIGN KEY (account_id) REFERENCES finance_accounts(id) ON DELETE RESTRICT
);

CREATE INDEX IF NOT EXISTS idx_ledger_entry_date ON finance_ledger_entries(entry_date);
CREATE INDEX IF NOT EXISTS idx_ledger_deal ON finance_ledger_entries(deal_id);
CREATE INDEX IF NOT EXISTS idx_ledger_account ON finance_ledger_entries(account_id);

CREATE TABLE IF NOT EXISTS finance_invoices (
    id SERIAL PRIMARY KEY,
    invoice_number VARCHAR(50) NOT NULL UNIQUE,
    deal_id INTEGER NULL,
    client_name VARCHAR(150) NOT NULL,
    amount DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    tax_amount DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    total_amount DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    due_date DATE NOT NULL,
    status VARCHAR(20) DEFAULT 'Sent' CHECK (status IN ('Draft', 'Sent', 'Paid', 'Overdue', 'Cancelled')),
    paid_at TIMESTAMP NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_invoices_status ON finance_invoices(status);

CREATE TABLE IF NOT EXISTS finance_expenses (
    id SERIAL PRIMARY KEY,
    category VARCHAR(100) NOT NULL DEFAULT 'Operations',
    title VARCHAR(200) NOT NULL,
    amount DECIMAL(12,2) NOT NULL,
    expense_date DATE NOT NULL,
    payment_method VARCHAR(50) DEFAULT 'Bank Transfer',
    paid_to VARCHAR(150) NULL,
    notes TEXT NULL,
    created_by INTEGER NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_expenses_category ON finance_expenses(category);
CREATE INDEX IF NOT EXISTS idx_expenses_date ON finance_expenses(expense_date);

-- ─────────────────────────────────────────────────────────────────────
-- PHASE 7: MARKETING AUTOMATION
-- ─────────────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS marketing_campaigns (
    id SERIAL PRIMARY KEY,
    name VARCHAR(200) NOT NULL,
    campaign_type VARCHAR(20) DEFAULT 'Email' CHECK (campaign_type IN ('Email', 'Social', 'Search', 'Portal', 'Event', 'SMS')),
    status VARCHAR(20) DEFAULT 'Draft' CHECK (status IN ('Draft', 'Active', 'Paused', 'Completed')),
    budget DECIMAL(12,2) DEFAULT 0.00,
    spent DECIMAL(12,2) DEFAULT 0.00,
    target_leads INTEGER DEFAULT 0,
    start_date DATE NULL,
    end_date DATE NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_campaigns_status ON marketing_campaigns(status);

CREATE TABLE IF NOT EXISTS marketing_automations (
    id SERIAL PRIMARY KEY,
    campaign_id INTEGER NULL,
    trigger_event VARCHAR(100) NOT NULL,
    channel VARCHAR(20) DEFAULT 'Email' CHECK (channel IN ('Email', 'SMS', 'WhatsApp')),
    template_subject VARCHAR(200) NOT NULL,
    template_body TEXT NOT NULL,
    delay_minutes INTEGER DEFAULT 0,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_mkt_auto_camp FOREIGN KEY (campaign_id) REFERENCES marketing_campaigns(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS marketing_landing_pages (
    id SERIAL PRIMARY KEY,
    title VARCHAR(200) NOT NULL,
    slug VARCHAR(100) NOT NULL UNIQUE,
    property_id INTEGER NULL,
    hero_tagline VARCHAR(255) NULL,
    custom_content TEXT NULL,
    visits_count INTEGER DEFAULT 0,
    inquiries_count INTEGER DEFAULT 0,
    is_published BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_lp_property FOREIGN KEY (property_id) REFERENCES properties(id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_lp_slug ON marketing_landing_pages(slug);

-- ─────────────────────────────────────────────────────────────────────
-- PHASE 8: COMMUNICATION & COLLABORATION
-- ─────────────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS comm_threads (
    id SERIAL PRIMARY KEY,
    thread_type VARCHAR(20) DEFAULT 'Internal' CHECK (thread_type IN ('Internal', 'Customer')),
    title VARCHAR(150) NOT NULL,
    property_id INTEGER NULL,
    created_by INTEGER NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_threads_creator FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_threads_type ON comm_threads(thread_type);

CREATE TABLE IF NOT EXISTS comm_messages (
    id SERIAL PRIMARY KEY,
    thread_id INTEGER NOT NULL,
    sender_id INTEGER NOT NULL,
    message_text TEXT NOT NULL,
    is_read BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_msg_thread FOREIGN KEY (thread_id) REFERENCES comm_threads(id) ON DELETE CASCADE,
    CONSTRAINT fk_msg_sender FOREIGN KEY (sender_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_msg_thread ON comm_messages(thread_id);

CREATE TABLE IF NOT EXISTS notifications (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL,
    title VARCHAR(150) NOT NULL,
    message TEXT NOT NULL,
    type VARCHAR(50) DEFAULT 'general',
    reference_url VARCHAR(255) NULL,
    is_read BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_notif_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_notif_user_read ON notifications(user_id, is_read);

CREATE TABLE IF NOT EXISTS appointments (
    id SERIAL PRIMARY KEY,
    property_id INTEGER NOT NULL,
    client_name VARCHAR(150) NOT NULL,
    client_email VARCHAR(150) NULL,
    client_phone VARCHAR(50) NULL,
    agent_id INTEGER NULL,
    scheduled_time TIMESTAMP NOT NULL,
    appointment_type VARCHAR(30) DEFAULT 'In_Person_Tour' CHECK (appointment_type IN ('In_Person_Tour', 'Virtual_Meeting', 'Consultation')),
    status VARCHAR(20) DEFAULT 'Scheduled' CHECK (status IN ('Scheduled', 'Completed', 'Cancelled', 'No_Show')),
    meeting_link VARCHAR(255) NULL,
    notes TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_appt_property FOREIGN KEY (property_id) REFERENCES properties(id) ON DELETE CASCADE,
    CONSTRAINT fk_appt_agent FOREIGN KEY (agent_id) REFERENCES agents(id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_appt_time ON appointments(scheduled_time);

-- ─────────────────────────────────────────────────────────────────────
-- PHASE 9 & 10: AI, SMART SEARCH, MAPS & LOCATION INTELLIGENCE
-- ─────────────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS ai_search_queries (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NULL,
    query_text VARCHAR(255) NOT NULL,
    parsed_filters JSONB NULL,
    results_count INTEGER DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS location_amenities (
    id SERIAL PRIMARY KEY,
    property_id INTEGER NOT NULL,
    amenity_type VARCHAR(20) NOT NULL CHECK (amenity_type IN ('School', 'Hospital', 'Metro', 'Mall', 'Airport', 'Park')),
    name VARCHAR(150) NOT NULL,
    distance_km DECIMAL(4,2) NOT NULL DEFAULT 1.00,
    travel_time_mins INTEGER DEFAULT 5,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_amenities_property FOREIGN KEY (property_id) REFERENCES properties(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_amenities_property ON location_amenities(property_id);

CREATE TABLE IF NOT EXISTS location_market_stats (
    id SERIAL PRIMARY KEY,
    city VARCHAR(100) NOT NULL,
    locality VARCHAR(100) NOT NULL,
    avg_price_sqft DECIMAL(10,2) NOT NULL DEFAULT 4500.00,
    price_growth_yoy DECIMAL(5,2) NOT NULL DEFAULT 7.50,
    rental_yield_avg DECIMAL(5,2) NOT NULL DEFAULT 4.20,
    demand_score INTEGER DEFAULT 75,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uk_city_locality UNIQUE (city, locality)
);

-- ─────────────────────────────────────────────────────────────────────
-- PHASE 11 & 12: ANALYTICS, BI, ENTERPRISE ADMIN & SECURITY
-- ─────────────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS custom_reports (
    id SERIAL PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    report_type VARCHAR(100) NOT NULL,
    filters JSONB NULL,
    metrics JSONB NULL,
    created_by INTEGER NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS roles (
    id SERIAL PRIMARY KEY,
    role_name VARCHAR(50) NOT NULL UNIQUE,
    description VARCHAR(200) NULL,
    is_system BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS permissions (
    id SERIAL PRIMARY KEY,
    module VARCHAR(50) NOT NULL,
    action VARCHAR(50) NOT NULL,
    description VARCHAR(150) NULL,
    CONSTRAINT uk_mod_action UNIQUE (module, action)
);

CREATE TABLE IF NOT EXISTS role_permissions (
    role_id INTEGER NOT NULL,
    permission_id INTEGER NOT NULL,
    PRIMARY KEY (role_id, permission_id),
    CONSTRAINT fk_rp_role FOREIGN KEY (role_id) REFERENCES roles(id) ON DELETE CASCADE,
    CONSTRAINT fk_rp_perm FOREIGN KEY (permission_id) REFERENCES permissions(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS branches (
    id SERIAL PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    code VARCHAR(50) NOT NULL UNIQUE,
    address VARCHAR(255) NULL,
    city VARCHAR(100) NOT NULL,
    state VARCHAR(100) NOT NULL,
    phone VARCHAR(50) NULL,
    manager_id INTEGER NULL,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS user_sessions (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL,
    token_hash VARCHAR(100) NOT NULL,
    ip_address VARCHAR(50) NULL,
    user_agent VARCHAR(255) NULL,
    last_activity TIMESTAMP NOT NULL,
    is_revoked BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_sessions_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_sessions_user ON user_sessions(user_id);

CREATE TABLE IF NOT EXISTS security_audit_logs (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NULL,
    event_type VARCHAR(100) NOT NULL,
    severity VARCHAR(20) DEFAULT 'Info' CHECK (severity IN ('Info', 'Warning', 'Critical')),
    details JSONB NULL,
    ip_address VARCHAR(50) NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_sec_audit_event ON security_audit_logs(event_type);
CREATE INDEX IF NOT EXISTS idx_sec_audit_time ON security_audit_logs(created_at);

-- ─────────────────────────────────────────────────────────────────────
-- PHASE 13, 14 & 15: LEGAL, INTEGRATIONS & PLATFORM FOUNDATION
-- ─────────────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS legal_templates (
    id SERIAL PRIMARY KEY,
    template_name VARCHAR(150) NOT NULL,
    agreement_type VARCHAR(30) DEFAULT 'Sale_Deed' CHECK (agreement_type IN ('Sale_Deed', 'Lease_Agreement', 'MOU', 'Agent_Brokerage')),
    template_body TEXT NOT NULL,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS legal_agreements (
    id SERIAL PRIMARY KEY,
    deal_id INTEGER NULL,
    property_id INTEGER NULL,
    template_id INTEGER NULL,
    agreement_title VARCHAR(200) NOT NULL,
    agreement_content TEXT NOT NULL,
    status VARCHAR(30) DEFAULT 'Draft' CHECK (status IN ('Draft', 'Under_Legal_Review', 'Approved', 'Pending_Signature', 'Executed', 'Rejected')),
    e_signature_buyer BOOLEAN DEFAULT FALSE,
    e_signature_seller BOOLEAN DEFAULT FALSE,
    signed_date TIMESTAMP NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_legal_status ON legal_agreements(status);

CREATE TABLE IF NOT EXISTS legal_approvals (
    id SERIAL PRIMARY KEY,
    agreement_id INTEGER NOT NULL,
    approver_id INTEGER NOT NULL,
    approver_role VARCHAR(50) NOT NULL,
    status VARCHAR(20) DEFAULT 'Approved' CHECK (status IN ('Approved', 'Rejected')),
    comments TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_legal_appr_agr FOREIGN KEY (agreement_id) REFERENCES legal_agreements(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS api_keys (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL,
    key_label VARCHAR(100) NOT NULL,
    api_key VARCHAR(64) NOT NULL UNIQUE,
    permissions_scope JSONB NULL,
    rate_limit_rpm INTEGER DEFAULT 60,
    is_active BOOLEAN DEFAULT TRUE,
    last_used_at TIMESTAMP NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_apikeys_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_apikeys_key ON api_keys(api_key);

CREATE TABLE IF NOT EXISTS webhook_subscriptions (
    id SERIAL PRIMARY KEY,
    target_url VARCHAR(255) NOT NULL,
    event_types JSONB NOT NULL,
    secret VARCHAR(64) NOT NULL,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS webhook_logs (
    id SERIAL PRIMARY KEY,
    webhook_id INTEGER NOT NULL,
    event_type VARCHAR(100) NOT NULL,
    payload JSONB NOT NULL,
    response_status INTEGER NULL,
    response_body TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_wh_logs_sub FOREIGN KEY (webhook_id) REFERENCES webhook_subscriptions(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS organizations (
    id SERIAL PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    slug VARCHAR(100) NOT NULL UNIQUE,
    logo_url TEXT NULL,
    tax_id VARCHAR(50) NULL,
    primary_phone VARCHAR(50) NULL,
    primary_email VARCHAR(150) NULL,
    currency VARCHAR(10) DEFAULT 'INR',
    fiscal_year_start VARCHAR(10) DEFAULT 'April',
    settings JSONB NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS org_memberships (
    id SERIAL PRIMARY KEY,
    organization_id INTEGER NOT NULL,
    user_id INTEGER NOT NULL,
    branch_id INTEGER NULL,
    role_id INTEGER NULL,
    is_primary BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_orgm_org FOREIGN KEY (organization_id) REFERENCES organizations(id) ON DELETE CASCADE,
    CONSTRAINT fk_orgm_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

-- ─────────────────────────────────────────────────────────────────────
-- STAGE 2: SAAS MULTI-TENANT SCHEMA
-- ─────────────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS saas_plans (
    id SERIAL PRIMARY KEY,
    slug VARCHAR(50) UNIQUE NOT NULL,
    name VARCHAR(100) NOT NULL,
    tagline VARCHAR(255),
    price_monthly DECIMAL(10,2) NOT NULL DEFAULT 0,
    price_yearly DECIMAL(10,2) NOT NULL DEFAULT 0,
    currency VARCHAR(10) DEFAULT 'INR',
    max_properties INTEGER DEFAULT 5,
    max_agents INTEGER DEFAULT 1,
    features JSONB NOT NULL,
    is_popular BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS subscriptions (
    id SERIAL PRIMARY KEY,
    organization_id INTEGER NOT NULL,
    plan_id INTEGER NOT NULL,
    billing_cycle VARCHAR(20) DEFAULT 'monthly' CHECK (billing_cycle IN ('monthly', 'yearly')),
    status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'trialing', 'past_due', 'canceled')),
    current_period_start TIMESTAMP NOT NULL,
    current_period_end TIMESTAMP NOT NULL,
    auto_renew BOOLEAN DEFAULT TRUE,
    payment_method VARCHAR(50) DEFAULT 'Simulated Card',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_sub_org FOREIGN KEY (organization_id) REFERENCES organizations(id) ON DELETE CASCADE,
    CONSTRAINT fk_sub_plan FOREIGN KEY (plan_id) REFERENCES saas_plans(id)
);

CREATE TABLE IF NOT EXISTS subscription_invoices (
    id SERIAL PRIMARY KEY,
    organization_id INTEGER NOT NULL,
    subscription_id INTEGER NOT NULL,
    invoice_number VARCHAR(50) UNIQUE NOT NULL,
    amount DECIMAL(10,2) NOT NULL,
    tax_amount DECIMAL(10,2) NOT NULL DEFAULT 0,
    currency VARCHAR(10) DEFAULT 'INR',
    status VARCHAR(20) DEFAULT 'paid' CHECK (status IN ('paid', 'pending', 'failed')),
    billing_reason VARCHAR(100) DEFAULT 'Subscription Creation',
    payment_method VARCHAR(50) DEFAULT 'Simulated Card',
    invoice_date TIMESTAMP NOT NULL,
    paid_at TIMESTAMP NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_sub_inv_org FOREIGN KEY (organization_id) REFERENCES organizations(id) ON DELETE CASCADE,
    CONSTRAINT fk_sub_inv_sub FOREIGN KEY (subscription_id) REFERENCES subscriptions(id) ON DELETE CASCADE
);

-- Attach updated_at triggers safely
DO $$
DECLARE
    tbl TEXT;
    tables_with_updated_at TEXT[] := ARRAY[
        'users', 'properties', 'property_documents', 'property_verifications',
        'property_checklists', 'property_inspections', 'property_maintenance',
        'saved_properties', 'saved_searches', 'property_collections',
        'crm_leads', 'agent_commissions', 'agent_quotas', 'deals',
        'deal_milestones', 'marketing_campaigns', 'marketing_landing_pages',
        'appointments', 'location_market_stats', 'legal_agreements', 'subscriptions'
    ];
BEGIN
    FOREACH tbl IN ARRAY tables_with_updated_at LOOP
        EXECUTE format('DROP TRIGGER IF EXISTS trg_%I_updated_at ON %I', tbl, tbl);
        EXECUTE format('CREATE TRIGGER trg_%I_updated_at BEFORE UPDATE ON %I FOR EACH ROW EXECUTE FUNCTION set_updated_at()', tbl, tbl);
    END LOOP;
END;
$$;
