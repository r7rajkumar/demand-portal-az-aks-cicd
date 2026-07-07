export default function StatusPill({ status }) {
  const styles = {
    pending: { background: '#FEF3E2', color: '#9A5B13', border: '#F5D9A8' },
    approved: { background: '#E7F5EC', color: '#1B6E3C', border: '#B7E3C6' },
  };
  const s = styles[status] || styles.pending;
  return (
    <span
      style={{
        background: s.background,
        color: s.color,
        border: `1px solid ${s.border}`,
        borderRadius: '999px',
        padding: '2px 10px',
        fontSize: '12px',
        fontWeight: 500,
        textTransform: 'capitalize',
        whiteSpace: 'nowrap',
      }}
    >
      {status}
    </span>
  );
}
