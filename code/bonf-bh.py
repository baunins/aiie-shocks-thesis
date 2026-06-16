def bonferroni(ps, N):
    """
    ps: lista de p valores crudos
    N: cantidad de regresiones
    """
    return [min(p * N, 1.0) for p in ps]

def benjamini_hochberg(ps):
    """
    ps: lista de p valores crudos
    """
    n = len(ps)
    order = sorted(range(n), key=lambda i: ps[i])  
    q = [0.0] * n
    prev = 1.0
    for rank in range(n, 0, -1):                
        i = order[rank - 1]
        prev = min(ps[i] * n / rank, prev)  
        q[i] = prev
    return q

N = len(ps)                      
pb = bonferroni(ps, N)            
qb = benjamini_hochberg(ps)     