import { useEffect, useState } from "react";
import { Link, useNavigate } from "react-router-dom";
import { Building2, ShieldCheck, AlertCircle, Mail, Lock, Eye, EyeOff, ArrowRight, X } from "lucide-react";
import api from "../api/axios";
import "./Login.css";

function Login() {
  const navigate = useNavigate();

  const [email, setEmail] = useState(() => localStorage.getItem("remember_email") || "");
  const [password, setPassword] = useState("");
  const [rememberMe, setRememberMe] = useState(() => Boolean(localStorage.getItem("remember_email")));
  const [showPassword, setShowPassword] = useState(false);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");
  const [showForgotModal, setShowForgotModal] = useState(false);

  useEffect(() => {
    const token = localStorage.getItem("token");
    if (token) {
      navigate("/dashboard", { replace: true });
    }
  }, [navigate]);

  const handleLogin = async (e) => {
    e.preventDefault();
    setError("");

    const cleanEmail = email.trim().toLowerCase();

    if (!cleanEmail || !password) {
      setError("Email and password are required.");
      return;
    }

    try {
      setLoading(true);

      const response = await api.post("/auth/login", {
        email: cleanEmail,
        password,
      });

      if (!response.data?.success || !response.data?.token) {
        setError(
          response.data?.message ||
            "Login failed. Please check your email and password.",
        );
        return;
      }

      const { token, user } = response.data;

      if (!user) {
        setError("User information was not returned by the server.");
        return;
      }

      // Remember me preference
      if (rememberMe) {
        localStorage.setItem("remember_email", cleanEmail);
      } else {
        localStorage.removeItem("remember_email");
      }

      // Store auth session
      localStorage.setItem("token", token);
      localStorage.setItem("user", JSON.stringify(user));

      navigate("/dashboard", { replace: true });
    } catch (err) {
      if (err.response) {
        setError(
          err.response.data?.message ||
            "Login failed. Please check your email and password.",
        );
      } else if (err.request) {
        setError("Could not connect to backend server. Please check your connection.");
      } else {
        setError("Login failed. Please try again.");
      }
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="estate-login-wrapper">
      {/* Cinematic Luxury Real Estate Background & Overlays */}
      <div className="estate-bg-image" aria-hidden="true" />
      <div className="estate-bg-overlay" aria-hidden="true" />
      <div className="estate-ambient-orb orb-1" aria-hidden="true" />
      <div className="estate-ambient-orb orb-2" aria-hidden="true" />

      <div className="estate-split-layout">
        {/* Left Side: Brand Narrative & Portfolio Showcase */}
        <section className="estate-hero-section">
          <div className="estate-brand-badge-row">
            <div className="estate-brand-logo-icon">
              <Building2 size={22} strokeWidth={1.5} />
            </div>
            <div className="estate-brand-text-block">
              <span className="estate-brand-name">RealEstate</span>
              <span className="estate-brand-tag">Architectural SaaS Platform</span>
            </div>
          </div>

          <div className="estate-hero-content">
            <div className="estate-hero-pill">
              <span className="estate-pill-dot" />
              <span>Next-Gen Real Estate Intelligence</span>
            </div>

            <h1 className="estate-hero-title">
              The Architectural Platform for <span className="estate-gradient-text">Elite Portfolios</span>
            </h1>

            <p className="estate-hero-description">
              Seamlessly orchestrate luxury property acquisitions, tenant relations, and multi-asset analytics within an enterprise-grade command center.
            </p>

            {/* Platform Live Metrics */}
            <div className="estate-metrics-grid">
              <div className="estate-metric-card">
                <span className="estate-metric-value">$2.4B+</span>
                <span className="estate-metric-label">Assets Managed</span>
              </div>
              <div className="estate-metric-card">
                <span className="estate-metric-value">4,800+</span>
                <span className="estate-metric-label">Luxury Properties</span>
              </div>
              <div className="estate-metric-card">
                <span className="estate-metric-value">99.8%</span>
                <span className="estate-metric-label">System Uptime</span>
              </div>
            </div>

            {/* Enterprise Trust Pill */}
            <div className="estate-trust-footer">
              <div className="estate-trust-icon">
                <ShieldCheck size={18} strokeWidth={1.5} />
              </div>
              <div className="estate-trust-info">
                <strong>Bank-Grade Encryption</strong>
                <span>SOC-2 Type II Certified • Multi-tenant Isolation</span>
              </div>
            </div>
          </div>
        </section>

        {/* Right Side: Glassmorphism Login Card */}
        <section className="estate-form-section">
          <div className="estate-glass-card">
            {/* Top Card Header */}
            <div className="estate-card-top">
              <div className="estate-card-brand-mini">
                <div className="estate-mini-badge">
                  <Building2 size={20} strokeWidth={1.5} />
                </div>
                <div>
                  <h2 className="estate-card-title">Welcome Back</h2>
                  <p className="estate-card-subtitle">Enter your credentials to access your workspace</p>
                </div>
              </div>

              {/* Sign In / Sign Up Mode Switcher Tabs */}
              <div className="estate-tabs" role="tablist" aria-label="Authentication mode">
                <button
                  type="button"
                  role="tab"
                  aria-selected="true"
                  className="estate-tab active"
                  id="tab-signin"
                >
                  Sign In
                </button>
                <button
                  type="button"
                  role="tab"
                  aria-selected="false"
                  className="estate-tab"
                  id="tab-signup"
                  onClick={() => navigate("/register")}
                >
                  Sign Up
                </button>
              </div>
            </div>

            {/* Error Notification */}
            {error && (
              <div className="estate-error-alert" role="alert">
                <AlertCircle size={18} strokeWidth={1.5} className="estate-alert-icon" />
                <span>{error}</span>
              </div>
            )}

            {/* Login Form */}
            <form onSubmit={handleLogin} className="estate-login-form" noValidate>
              {/* Email Field */}
              <div className="estate-field-group">
                <label htmlFor="login-email" className="estate-field-label">
                  Work Email
                </label>
                <div className="estate-input-wrapper">
                  <span className="estate-input-icon" aria-hidden="true">
                    <Mail size={18} strokeWidth={1.5} />
                  </span>
                  <input
                    id="login-email"
                    type="email"
                    className="estate-input"
                    placeholder="e.g. admin@realestate.com"
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                    autoComplete="email"
                    autoFocus
                    required
                  />
                </div>
              </div>

              {/* Password Field */}
              <div className="estate-field-group">
                <div className="estate-field-label-row">
                  <label htmlFor="login-password" className="estate-field-label">
                    Password
                  </label>
                </div>
                <div className="estate-input-wrapper">
                  <span className="estate-input-icon" aria-hidden="true">
                    <Lock size={18} strokeWidth={1.5} />
                  </span>
                  <input
                    id="login-password"
                    type={showPassword ? "text" : "password"}
                    className="estate-input estate-input-pw"
                    placeholder="Enter your workspace password"
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    autoComplete="current-password"
                    required
                  />
                  <button
                    type="button"
                    className="estate-pw-toggle"
                    aria-label={showPassword ? "Hide password" : "Show password"}
                    onClick={() => setShowPassword((prev) => !prev)}
                    title={showPassword ? "Hide password" : "Show password"}
                  >
                    {showPassword ? (
                      <EyeOff size={18} strokeWidth={1.5} />
                    ) : (
                      <Eye size={18} strokeWidth={1.5} />
                    )}
                  </button>
                </div>
              </div>

              {/* Remember Me & Forgot Password Row */}
              <div className="estate-form-options">
                <label className="estate-checkbox-label">
                  <input
                    type="checkbox"
                    checked={rememberMe}
                    onChange={(e) => setRememberMe(e.target.checked)}
                    className="estate-checkbox"
                    id="remember-me-checkbox"
                  />
                  <span>Remember me</span>
                </label>

                <button
                  type="button"
                  className="estate-forgot-btn"
                  onClick={() => setShowForgotModal(true)}
                  id="forgot-password-link"
                >
                  Forgot password?
                </button>
              </div>

              {/* Primary Purple CTA Button */}
              <button
                type="submit"
                className="estate-submit-btn"
                disabled={loading}
                id="login-submit-button"
              >
                {loading ? (
                  <span className="estate-btn-spinner-wrap">
                    <span className="estate-spinner" aria-hidden="true" />
                    <span>Authenticating...</span>
                  </span>
                ) : (
                  <span className="estate-btn-content">
                    <span>Sign In to Workspace</span>
                    <ArrowRight size={18} strokeWidth={1.5} />
                  </span>
                )}
              </button>

              {/* Navigation Links */}
              <div className="estate-card-footer">
                <p className="estate-footer-signup">
                  Don't have an account?{" "}
                  <Link to="/register" className="estate-link-accent" id="register-nav-link">
                    Create an account
                  </Link>
                </p>

                <div className="estate-footer-divider">
                  <span />
                  <span>or</span>
                  <span />
                </div>

                <p className="estate-footer-guest">
                  <Link to="/properties" className="estate-link-guest" id="guest-browse-link" style={{ display: "inline-flex", alignItems: "center", gap: "6px" }}>
                    Browse properties as guest <ArrowRight size={15} strokeWidth={1.5} />
                  </Link>
                </p>
              </div>
            </form>
          </div>
        </section>
      </div>

      {/* Forgot Password Modal */}
      {showForgotModal && (
        <div className="estate-modal-backdrop" role="dialog" aria-modal="true" aria-labelledby="forgot-modal-title">
          <div className="estate-modal-card">
            <div className="estate-modal-header">
              <div className="estate-modal-icon-wrap">
                <Lock size={22} strokeWidth={1.5} />
              </div>
              <div>
                <h3 id="forgot-modal-title" className="estate-modal-title">Password Assistance</h3>
                <p className="estate-modal-subtitle">Enterprise Workspace Recovery</p>
              </div>
              <button
                type="button"
                className="estate-modal-close"
                onClick={() => setShowForgotModal(false)}
                aria-label="Close dialog"
              >
                <X size={16} strokeWidth={1.5} />
              </button>
            </div>

            <div className="estate-modal-body">
              <p>
                To reset your workspace credentials or restore access, please contact your organization's RealEstate workspace administrator.
              </p>
              <div className="estate-modal-tip">
                <strong>Standard Demo Account:</strong>
                <code>Email: admin@realestate.com</code>
                <code>Password: Demo@123</code>
              </div>
            </div>

            <div className="estate-modal-footer">
              <button
                type="button"
                className="estate-modal-btn"
                onClick={() => setShowForgotModal(false)}
              >
                Got It
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

export default Login;
