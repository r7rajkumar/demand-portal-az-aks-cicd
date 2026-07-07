import StatusPill from './StatusPill.jsx';

export default function RequestTable({ requests, onApprove }) {
  if (requests.length === 0) {
    return <p className="empty-state">No requests yet. Submit one using the form above.</p>;
  }

  return (
    <table className="request-table">
      <thead>
        <tr>
          <th>ID</th>
          <th>Requester</th>
          <th>Resource type</th>
          <th>Justification</th>
          <th>Status</th>
          <th></th>
        </tr>
      </thead>
      <tbody>
        {requests.map((r) => (
          <tr key={r.id}>
            <td>#{r.id}</td>
            <td>{r.requester}</td>
            <td>
              <code className="resource-chip">{r.resource_type}</code>
            </td>
            <td className="justification-cell">{r.justification}</td>
            <td>
              <StatusPill status={r.status} />
            </td>
            <td>
              {r.status === 'pending' && (
                <button className="approve-btn" onClick={() => onApprove(r.id)}>
                  Approve
                </button>
              )}
            </td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}
