import { supabase } from '../lib/supabase';
import { Post } from '../types/post';
import { DB_TABLES } from '../config/database';

/**
 * "autor_nome" é uma coluna calculada no banco (migração acesso_publico_sem_service_role):
 * devolve só o nome do autor, sem e-mail, e funciona também para visitantes (que não leem `usuarios`).
 */
const POST_COLUMNS = '*, autor_nome';
const DEFAULT_AUTHOR = 'Santos & Nascimento';

type PostRow = Omit<Post, 'autor'> & { autor: string; autor_nome: string | null };

const toPost = ({ autor_nome, ...row }: PostRow): Post => ({
  ...row,
  autor: autor_nome ? { nome: autor_nome } : DEFAULT_AUTHOR
});

/**
 * PostsService - Single Source of Truth para acceso a datos de posts_sociais
 * Centraliza todas las operaciones CRUD para mantener SSoT
 */
export class PostsService {
  /**
   * Obtiene todos los posts (publicados y no publicados)
   * Requiere autenticación de admin
   */
  static async getAllPosts(): Promise<Post[]> {
    try {
      const { data, error } = await supabase
        .from(DB_TABLES.POSTS)
        .select(POST_COLUMNS)
        .order('data_criacao', { ascending: false });

      if (error) throw error;

      return ((data || []) as unknown as PostRow[]).map(toPost);
    } catch (error) {
      console.error('Error fetching all posts:', error);
      throw error;
    }
  }

  /**
   * Obtiene posts publicados con límite opcional
   * Usado en páginas públicas y carousel
   */
  static async getPublishedPosts(limit?: number): Promise<Post[]> {
    try {
      let query = supabase
        .from(DB_TABLES.POSTS)
        .select(POST_COLUMNS)
        .eq('publicado', true)
        .order('data_criacao', { ascending: false });

      if (limit) {
        query = query.limit(limit);
      }

      const { data, error } = await query;

      if (error) throw error;
      return ((data || []) as unknown as PostRow[]).map(toPost);
    } catch (error) {
      console.error('Error fetching published posts:', error);
      throw error;
    }
  }

  /**
   * Obtiene posts destacados publicados con límite opcional
   * Usado en homepage y secciones especiales
   */
  static async getFeaturedPosts(limit?: number): Promise<Post[]> {
    try {
      let query = supabase
        .from(DB_TABLES.POSTS)
        .select(POST_COLUMNS)
        .eq('publicado', true)
        .eq('destaque', true)
        .order('data_criacao', { ascending: false });

      if (limit) {
        query = query.limit(limit);
      }

      const { data, error } = await query;

      if (error) throw error;
      return ((data || []) as unknown as PostRow[]).map(toPost);
    } catch (error) {
      console.error('Error fetching featured posts:', error);
      throw error;
    }
  }

  /**
   * Obtiene un post por ID
   */
  static async getPostById(id: string): Promise<Post | null> {
    try {
      const { data, error } = await supabase
        .from(DB_TABLES.POSTS)
        .select('*')
        .eq('id', id)
        .single();

      if (error) throw error;
      return data as Post;
    } catch (error) {
      console.error('Error fetching post by ID:', error);
      return null;
    }
  }

  /**
   * Verifica si existen posts destacados publicados
   * Usado para mostrar/ocultar secciones
   */
  static async hasFeaturedPosts(): Promise<boolean> {
    try {
      const { count, error } = await supabase
        .from(DB_TABLES.POSTS)
        .select('id', { count: 'exact', head: true })
        .eq('publicado', true)
        .eq('destaque', true);

      if (error) throw error;
      return (count ?? 0) > 0;
    } catch (error) {
      console.error('Error checking featured posts:', error);
      return false;
    }
  }

  /**
   * Crea un nuevo post
   * Requiere autenticación
   */
  static async createPost(post: Omit<Post, 'id' | 'data_criacao' | 'data_atualizacao'>): Promise<Post> {
    try {
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) {
        throw new Error('Usuário não autenticado');
      }

      const { data, error } = await supabase
        .from(DB_TABLES.POSTS)
        .insert([post])
        .select()
        .single();

      if (error) {
        console.error('Erro Supabase ao criar post:', error);
        throw new Error(`Erro ao criar post: ${error.message}`);
      }

      return data as Post;
    } catch (error) {
      console.error('Error creating post:', error);
      throw error;
    }
  }

  /**
   * Actualiza un post existente
   * Requiere autenticación
   */
  static async updatePost(id: string, updates: Partial<Post>): Promise<Post> {
    try {
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) {
        throw new Error('Usuário não autenticado');
      }

      const { data, error } = await supabase
        .from(DB_TABLES.POSTS)
        .update(updates)
        .eq('id', id)
        .select()
        .single();

      if (error) {
        console.error('Erro Supabase ao atualizar post:', error);
        throw new Error(`Erro ao atualizar post: ${error.message}`);
      }

      return data as Post;
    } catch (error) {
      console.error('Error updating post:', error);
      throw error;
    }
  }

  /**
   * Suma o resta un like de forma atómica (la RPC solo actúa sobre posts publicados)
   * Usado en páginas públicas sin autenticación; devuelve el total actual
   */
  static async adjustLikes(id: string, delta: 1 | -1): Promise<number | null> {
    try {
      const { data, error } = await supabase.rpc('ajustar_likes_post', {
        p_post_id: id,
        p_delta: delta
      });

      if (error) {
        console.error('Error al actualizar likes:', error);
        throw error;
      }

      return data as number | null;
    } catch (error) {
      console.error('Error updating likes:', error);
      throw error;
    }
  }

  /**
   * Cambia el estado de publicación de un post
   * Requiere autenticación
   */
  static async togglePublished(id: string, publicado: boolean): Promise<Post> {
    return await this.updatePost(id, { publicado });
  }

  /**
   * Elimina un post
   * Requiere autenticación
   */
  static async deletePost(id: string): Promise<void> {
    try {
      const { error } = await supabase
        .from(DB_TABLES.POSTS)
        .delete()
        .eq('id', id);

      if (error) throw error;
    } catch (error) {
      console.error('Error deleting post:', error);
      throw error;
    }
  }
}
