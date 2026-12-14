export default function PaginacaoEscopo({titulo,offset,limite,quantidade,bloqueado,mudar}){
  return <div className="stock-actions stock-offset" role="group" aria-label={titulo}>
    <span className="fleet-muted">{titulo} · Página {Math.floor(offset/limite)+1} · {quantidade} registro(s)</span>
    <button type="button" className="fleet-secondary" disabled={bloqueado||offset===0} onClick={()=>mudar(Math.max(0,offset-limite))}>Anterior</button>
    <button type="button" className="fleet-secondary" disabled={bloqueado||quantidade<limite} onClick={()=>mudar(offset+limite)}>Próxima</button>
  </div>;
}
