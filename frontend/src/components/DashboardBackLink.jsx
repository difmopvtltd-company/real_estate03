import { Link } from "react-router-dom";
import { ArrowLeft } from "lucide-react";
import "./DashboardBackLink.css";

function DashboardBackLink({ label = "Dashboard", to = "/dashboard", className = "" }) {
  const cleanLabel = typeof label === "string" ? label.replace(/^←\s*/, "") : label;
  return (
    <Link to={to} className={`dashboard-back-link ${className}`.trim()} style={{ display: "inline-flex", alignItems: "center", gap: "6px" }}>
      <ArrowLeft size={15} strokeWidth={1.5} /> {cleanLabel}
    </Link>
  );
}

export default DashboardBackLink;
