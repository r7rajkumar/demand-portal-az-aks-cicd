import { useEffect, useState, useCallback } from 'react';
import { api } from './api.js';
import RequestForm from './RequestForm.jsx';
import RequestTable from './RequestTable.jsx';

export default function App() {
  const [requests, setRequests] = useState([]);
  const [loading, setLoading] = useState(true);
  const [submitting, setSubmitting] = useState(false);
  const [loadError, setLoadError] = useState(null);

  const loadRequests = useCallback(async () => {
    try {
      const data = await api.listRequests();
      setRequests(data);
      setLoadError(null);
    } catch (err) {
      setLoadError(err.message);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    loadRequests();
  }, [loadRequests]);

  async function handleCreate(payload) {
    setSubmitting(true);
    try {
      await api.createRequest(payload);
      await loadRequests();
    } finally {
      setSubmitting(false);
    }
  }

  async function handleApprove(id) {
    await api.approveRequest(id);
    await loadRequests();
  }

  return (
    <div className="page">
      <header className="page-header">
        <h1>Self-Service Demand Portal</h1>
        <p>Request intake, approval workflow, and status tracking for infrastructure resources.</p>
      </header>

      <main>
        <RequestForm onSubmit={handleCreate} submitting={submitting} />

        <section className="dashboard">
          <h2>All requests</h2>
          {loading && <p>Loading…</p>}
          {loadError && <p className="error-text">Could not load requests: {loadError}</p>}
          {!loading && !loadError && <RequestTable requests={requests} onApprove={handleApprove} />}
        </section>
      </main>
    </div>
  );
}
