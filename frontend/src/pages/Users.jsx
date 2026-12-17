import { useCallback, useEffect, useState } from "react";
import { RefreshCw, Users as UsersIcon, X } from "lucide-react";
import api from "../api/axios";
import AdminSidebar from "../components/AdminSidebar/AdminSidebar";
import DashboardBackLink from "../components/DashboardBackLink";
import "../App.css";
import "./Users.css";

function Users() {
  const [users, setUsers] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [updatingId, setUpdatingId] = useState(null);

  const fetchUsers = useCallback(async () => {
    try {
      setLoading(true);
      setError("");

      const response = await api.get("/admin/users");

      if (response.data.success) {
        setUsers(response.data.users || []);
      } else {
        setUsers([]);
        setError(
          response.data.message || "Failed to load users.",
        );
      }
    } catch (err) {
      console.error("Users Error:", err);

      setError(
        err.response?.data?.message || "Failed to load users.",
      );
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    fetchUsers();
  }, [fetchUsers]);

  const updateUserRole = async (userId, role) => {
    try {
      setUpdatingId(userId);
      setError("");

      const response = await api.put(`/admin/users/${userId}/role`, { role });

      if (response.data.success) {
        setUsers((currentUsers) =>
          currentUsers.map((user) =>
            user.id === userId ? { ...user, role } : user,
          ),
        );
      } else {
        setError(
          response.data.message ||
            "Failed to update user role.",
        );
      }
    } catch (err) {
      console.error("Update User Role Error:", err);

      setError(
        err.response?.data?.message ||
          "Failed to update user role.",
      );
    } finally {
      setUpdatingId(null);
    }
  };

  const getRoleClass = (role) => {
    switch (role) {
      case "admin":
        return "admin";
      case "agent":
        return "agent";
      case "user":
        return "user";
      default:
        return "user";
    }
  };

  return (
    <div className="admin-layout">
      <AdminSidebar />
      <main className="main-content">
        <div className="users-page">
          <div className="users-header">
            <div>
              <span className="users-label">ADMIN MANAGEMENT</span>
              <h1>Users</h1>
              <p>
                {loading
                  ? "Manage all registered users."
                  : "Manage all registered users from one place."}
              </p>
            </div>

            <div className="users-header-actions">
              <DashboardBackLink />
              {!loading && (
                <button
                  type="button"
                  className="users-refresh-btn"
                  onClick={fetchUsers}
                  disabled={loading}
                  style={{ display: "inline-flex", alignItems: "center", gap: "6px" }}
                >
                  <RefreshCw size={15} strokeWidth={1.5} /> Refresh
                </button>
              )}
            </div>
          </div>

          {loading ? (
            <div className="users-loading">
              <div className="users-loader"></div>
              <p>Loading users...</p>
            </div>
          ) : (
            <>
              {error && (
                <div className="users-error">
                  <span>{error}</span>

                  <button type="button" onClick={() => setError("")}>
                    <X size={15} strokeWidth={1.5} />
                  </button>
                </div>
              )}

              {!error && users.length === 0 && (
                <div className="users-empty">
                  <div className="users-empty-icon">
                    <UsersIcon size={32} strokeWidth={1.5} />
                  </div>
                  <h3>No Users Found</h3>
                  <p>Currently there are no registered users.</p>
                </div>
              )}

              {users.length > 0 && (
                <div className="users-table-card">
                  <div className="users-table-wrapper">
                    <table className="users-table">
                      <thead>
                        <tr>
                          <th>ID</th>
                          <th>User</th>
                          <th>Email</th>
                          <th>Phone</th>
                          <th>Role</th>
                          <th>Created</th>
                          <th>Action</th>
                        </tr>
                      </thead>

                      <tbody>
                        {users.map((user) => (
                          <tr key={user.id}>
                            <td>
                              <span className="user-id">#{user.id}</span>
                            </td>

                            <td>
                              <div className="user-info">
                                <div className="user-avatar">
                                  {(user.name || "U")
                                    .charAt(0)
                                    .toUpperCase()}
                                </div>

                                <strong>
                                  {user.name || "Unknown User"}
                                </strong>
                              </div>
                            </td>

                            <td>
                              <span className="user-email">
                                {user.email || "-"}
                              </span>
                            </td>

                            <td>{user.phone || "-"}</td>

                            <td>
                              <span
                                className={`role-badge ${getRoleClass(
                                  user.role,
                                )}`}
                              >
                                {user.role || "user"}
                              </span>
                            </td>

                            <td>
                              {user.created_at
                                ? new Date(
                                    user.created_at,
                                  ).toLocaleDateString("en-IN")
                                : "-"}
                            </td>

                            <td>
                              <select
                                className="role-select"
                                value={user.role || "user"}
                                disabled={
                                  updatingId === user.id
                                }
                                onChange={(e) =>
                                  updateUserRole(
                                    user.id,
                                    e.target.value,
                                  )
                                }
                              >
                                <option value="user">User</option>
                                <option value="agent">Agent</option>
                                <option value="admin">Admin</option>
                              </select>
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                </div>
              )}
            </>
          )}
        </div>
      </main>
    </div>
  );
}

export default Users;